import XCTest
import SwiftData
@testable import CashDesk

final class ClientServiceTests: XCTestCase {
    func testFirstWinSetsWonDateAndCreatesDefaultPaymentPlan() {
        let store = TestStore()
        let client = store.makeClient(stage: .negotiation, value: 3_500)

        let outcome = store.clientService().changeStage(client, to: .inProgress)

        XCTAssertTrue(outcome.didChange)
        XCTAssertTrue(outcome.isFirstWin)
        XCTAssertEqual(outcome.createdPayments, 2)
        XCTAssertEqual(client.wonAt, TestDates.now)
        let payments = client.sortedPayments
        XCTAssertEqual(payments.map(\.label), [PaymentService.depositLabel, PaymentService.finalLabel])
        XCTAssertEqual(payments.map(\.amount), [1_750, 1_750])
        XCTAssertEqual(payments[0].dueDate, TestDates.calendar.startOfDay(for: TestDates.now))
        XCTAssertEqual(TestDates.calendar.daysBetween(payments[0].dueDate, payments[1].dueDate), 21)
    }

    func testOddValueSplitsWithoutLosingMoney() {
        let store = TestStore()
        let client = store.makeClient(stage: .offer, value: 3_333)
        store.clientService().changeStage(client, to: .inProgress)
        XCTAssertEqual(client.paymentsTotal, 3_333)
    }

    func testWinDoesNotDuplicateExistingPaymentsOrRepeatOnSecondWin() {
        let store = TestStore()
        let client = store.makeClient(stage: .negotiation, value: 3_000)
        store.addPayment(to: client, amount: 3_000, due: TestDates.now)
        let service = store.clientService()

        let first = service.changeStage(client, to: .inProgress)
        XCTAssertTrue(first.isFirstWin)
        XCTAssertEqual(first.createdPayments, 0)
        XCTAssertEqual(client.payments.count, 1)

        service.changeStage(client, to: .negotiation)
        let second = service.changeStage(client, to: .inProgress)
        XCTAssertFalse(second.isFirstWin)
        XCTAssertEqual(client.payments.count, 1)
    }

    func testZeroValueWinCreatesNoPayments() {
        let store = TestStore()
        let client = store.makeClient(stage: .offer, value: 0)
        let outcome = store.clientService().changeStage(client, to: .inProgress)
        XCTAssertTrue(outcome.isFirstWin)
        XCTAssertTrue(client.payments.isEmpty)
    }

    func testEveryStageChangeWritesSystemHistoryEntry() {
        let store = TestStore()
        let client = store.makeClient(stage: .new)
        let service = store.clientService()
        service.changeStage(client, to: .contacted)
        service.changeStage(client, to: .contacted)
        service.changeStage(client, to: .lost, lostReason: .tooExpensive)

        let system = client.activities.filter(\.isSystem).map(\.text)
        XCTAssertEqual(system.count, 2)
        XCTAssertTrue(system.contains("Etap: Do kontaktu → Skontaktowano"))
        XCTAssertTrue(system.contains("Etap: Skontaktowano → Przegrany · powód: Za drogo"))
    }

    func testLostKeepsReachedStagesAndSetsCloseData() {
        let store = TestStore()
        let client = store.makeClient(stage: .new)
        let service = store.clientService()
        service.changeStage(client, to: .offer)
        service.changeStage(client, to: .lost, lostReason: .competitor)

        XCTAssertEqual(client.stage, .lost)
        XCTAssertEqual(client.lostReason, .competitor)
        XCTAssertEqual(client.closedAt, TestDates.now)
        XCTAssertEqual(client.reachedStages, [.new, .contacted, .offer, .lost])

        service.changeStage(client, to: .negotiation)
        XCTAssertNil(client.closedAt)
        XCTAssertNil(client.lostReason)
    }

    func testFirstContactActivityMovesNewLeadForward() {
        let store = TestStore()
        let service = store.clientService()

        let called = store.makeClient("A", stage: .new)
        service.addActivity(to: called, type: .call, text: "Rozmowa")
        XCTAssertEqual(called.stage, .contacted)

        let offered = store.makeClient("B", stage: .new)
        service.addActivity(to: offered, type: .offer, text: "Oferta")
        XCTAssertEqual(offered.stage, .offer)

        let noted = store.makeClient("C", stage: .new)
        service.addActivity(to: noted, type: .note, text: "Notatka")
        XCTAssertEqual(noted.stage, .new)

        let negotiating = store.makeClient("D", stage: .negotiation)
        service.addActivity(to: negotiating, type: .call, text: "Rozmowa")
        XCTAssertEqual(negotiating.stage, .negotiation)
    }

    func testCompleteNextStepRecordsHistoryAndClearsStep() {
        let store = TestStore()
        let client = store.makeClient(stage: .offer, nextDate: TestDates.days(-1))
        client.nextAction = "Zadzwonić w sprawie oferty"

        store.clientService().completeNextStep(client)

        XCTAssertEqual(client.nextAction, "")
        XCTAssertNil(client.nextDate)
        let entry = client.activities.first { !$0.isSystem }
        XCTAssertEqual(entry?.text, "Zrobione: Zadzwonić w sprawie oferty")
        XCTAssertEqual(entry?.type, .offer, "„oferty” wins over „Zadzwonić” – it is about the offer")
    }

    func testInferredActivityType() {
        XCTAssertEqual(ActivityType.inferred(from: "Zadzwonić do klienta"), .call)
        XCTAssertEqual(ActivityType.inferred(from: "Wysłać maila"), .email)
        XCTAssertEqual(ActivityType.inferred(from: "Spotkanie w biurze"), .meeting)
        XCTAssertEqual(ActivityType.inferred(from: "Przygotować projekt"), .note)
    }

    func testSnoozeMovesOverdueStepRelativeToToday() {
        let store = TestStore()
        let calendar = TestDates.calendar
        let overdue = store.makeClient("A", nextDate: TestDates.days(-5))
        let future = store.makeClient("B", nextDate: TestDates.days(4))
        let none = store.makeClient("C")
        let service = store.clientService()

        service.snooze(overdue, days: 1)
        service.snooze(future, days: 3)
        service.snooze(none, days: 1)

        XCTAssertEqual(overdue.nextDate, calendar.startOfDay(for: TestDates.days(1)))
        XCTAssertEqual(future.nextDate, calendar.startOfDay(for: TestDates.days(7)))
        XCTAssertEqual(none.nextDate, calendar.startOfDay(for: TestDates.days(1)))
    }

    func testCreateFromDraftTrimsAndStoresNextStep() {
        let store = TestStore()
        var draft = ClientDraft()
        draft.company = "  Hotel Pod Lipami  "
        draft.nextDate = TestDates.days(0, hour: 18)
        let client = store.clientService().create(from: draft)

        XCTAssertEqual(client.company, "Hotel Pod Lipami")
        XCTAssertEqual(client.stage, .new)
        XCTAssertEqual(client.nextAction, "Pierwszy kontakt")
        XCTAssertEqual(client.nextDate, TestDates.calendar.startOfDay(for: TestDates.now))
        XCTAssertEqual(client.reachedStages, [.new])
        XCTAssertFalse(ClientDraft().isValid)
    }

    func testApplyPackageSetsValue() {
        let store = TestStore()
        let client = store.makeClient(value: 0)
        let package = Package(name: "Sklep internetowy", price: 7_500, sortOrder: 0)
        store.context.insert(package)
        store.clientService().applyPackage(package, to: client)
        XCTAssertEqual(client.value, 7_500)
        XCTAssertEqual(client.packageName, "Sklep internetowy")
    }
}
