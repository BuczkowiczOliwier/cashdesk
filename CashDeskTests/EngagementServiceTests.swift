import XCTest
import SwiftData
@testable import CashDesk

/// Realizacje and Opieka: moves between engagements, phases, payments, deadlines and renewals.
final class EngagementServiceTests: XCTestCase {
    private var calendar: Calendar { TestDates.calendar }

    private func service(_ store: TestStore) -> EngagementService {
        EngagementService(context: store.context, calendar: TestDates.calendar, now: { TestDates.now })
    }

    func testExistingClientsAreProspects() {
        let client = Client(company: "Stary klient")
        XCTAssertNil(client.engagementRaw)
        XCTAssertEqual(client.engagement, .prospect)
        XCTAssertEqual(client.callAttempts, 0)
        XCTAssertTrue(client.projectTasks.isEmpty)
    }

    func testMoveToRealizationWinsTheDealAndWritesHistory() {
        let store = TestStore()
        let client = store.makeClient(stage: .offer, value: 3_000)
        let outcome = service(store).moveToRealization(client)

        XCTAssertEqual(client.engagement, .realization)
        XCTAssertEqual(client.stage, .inProgress)
        XCTAssertTrue(outcome.isFirstWin)
        XCTAssertEqual(client.payments.count, 2, "the usual 50/50 plan")
        XCTAssertEqual(client.projectPhase, .brief)
        XCTAssertEqual(client.projectTasks.count, EngagementService.defaultTasks.count)
        XCTAssertTrue(client.activities.contains { $0.text == "Przeniesiono: Potencjalny → Realizacja" })
        XCTAssertFalse(CallQueueService.isEligible(client))
    }

    func testMoveToCareWithFeeAndBackToProspects() {
        let store = TestStore()
        let client = store.makeClient(stage: .inProgress)
        client.website = "piekarnia.pl"
        let engagements = service(store)
        engagements.moveToRealization(client)
        engagements.moveToCare(client, monthlyFee: 150, startDate: TestDates.days(1))

        XCTAssertEqual(client.engagement, .care)
        XCTAssertEqual(client.stage, .done)
        XCTAssertEqual(client.careMonthlyFee, 150)
        XCTAssertEqual(client.careStartDate, calendar.startOfDay(for: TestDates.days(1)))
        XCTAssertEqual(client.publishedURL, "piekarnia.pl")
        XCTAssertEqual(client.projectPhase, .published)
        XCTAssertTrue(client.activities.contains { $0.text.hasPrefix("Przeniesiono: Realizacja → Opieka · abonament 150") })

        engagements.moveToProspects(client)
        XCTAssertEqual(client.engagement, .prospect)
        XCTAssertNil(client.engagementRaw)
        XCTAssertEqual(client.stage, .negotiation)
        XCTAssertTrue(client.activities.contains { $0.text == "Przeniesiono: Opieka → Potencjalny" })
    }

    func testPublishingAsksForCare() {
        let store = TestStore()
        let client = store.makeClient(stage: .inProgress)
        let engagements = service(store)
        engagements.moveToRealization(client)
        XCTAssertFalse(engagements.setPhase(.design, for: client))
        XCTAssertFalse(engagements.setPhase(.design, for: client), "same phase – nothing happens")
        XCTAssertTrue(engagements.setPhase(.published, for: client))
        XCTAssertEqual(ProjectPhase.brief.progress, 0.2)
        XCTAssertEqual(ProjectPhase.published.progress, 1)
        XCTAssertEqual(ProjectPhase.design.next, .approval)
    }

    func testPaymentStatusFollowsThePaymentPlan() {
        let store = TestStore()
        let client = store.makeClient(stage: .offer, value: 4_000)
        let engagements = service(store)
        XCTAssertEqual(EngagementService.paymentStatus(for: client), .waiting)

        engagements.setPaymentStatus(.deposit, for: client)
        XCTAssertEqual(client.payments.count, 2)
        XCTAssertEqual(EngagementService.paymentStatus(for: client), .deposit)
        XCTAssertEqual(client.paidAmount, 2_000)

        engagements.setPaymentStatus(.paidInFull, for: client)
        XCTAssertEqual(EngagementService.paymentStatus(for: client), .paidInFull)

        engagements.setPaymentStatus(.waiting, for: client)
        XCTAssertEqual(client.paidAmount, 0)

        let free = store.makeClient("Bez kwoty", value: 0)
        XCTAssertFalse(EngagementService.canSetPaymentStatus(for: free))
    }

    func testChecklist() {
        let store = TestStore()
        let client = store.makeClient()
        let engagements = service(store)
        engagements.addTask("  Zdjęcia  ", to: client)
        engagements.addTask("   ", to: client)
        XCTAssertEqual(client.projectTasks.map(\.title), ["Zdjęcia"])
        let id = client.projectTasks[0].id
        engagements.toggleTask(id, of: client)
        XCTAssertTrue(client.projectTasks[0].isDone)
        engagements.removeTask(id, from: client)
        XCTAssertNil(client.projectTasksJSON)
    }

    func testDeadlineStatusAndSorting() {
        XCTAssertEqual(EngagementService.deadlineStatus(nil, now: TestDates.now, calendar: calendar), .none)
        XCTAssertEqual(EngagementService.deadlineStatus(TestDates.days(-1), now: TestDates.now, calendar: calendar), .overdue)
        XCTAssertEqual(EngagementService.deadlineStatus(TestDates.days(0), now: TestDates.now, calendar: calendar), .soon)
        XCTAssertEqual(EngagementService.deadlineStatus(TestDates.days(2), now: TestDates.now, calendar: calendar), .soon)
        XCTAssertEqual(EngagementService.deadlineStatus(TestDates.days(3), now: TestDates.now, calendar: calendar), .normal)

        let store = TestStore()
        for (name, offset) in [("C", 9), ("A", nil), ("B", 2)] as [(String, Int?)] {
            let client = store.makeClient(name, stage: .inProgress)
            client.engagement = .realization
            client.projectDeadline = offset.map { TestDates.days($0) }
        }
        store.makeClient("Prospekt", stage: .inProgress)
        let sorted = EngagementService.realizationClients(store.context.fetchAll(Client.self))
        XCTAssertEqual(sorted.map(\.company), ["B", "C", "A"])
        XCTAssertEqual(EngagementService.wonProspects(store.context.fetchAll(Client.self)).map(\.company), ["Prospekt"])
    }

    func testCareSummaryAndRenewalReminders() {
        let store = TestStore()
        let first = store.makeClient("Hotel", stage: .done)
        first.engagement = .care
        first.careMonthlyFee = 150
        first.domainRenewal = TestDates.days(30)
        first.hostingRenewal = TestDates.days(-3)
        let second = store.makeClient("Bar", stage: .done)
        second.engagement = .care
        second.careMonthlyFee = 99
        second.hostingRenewal = TestDates.days(5)
        store.makeClient("Oddany bez opieki", stage: .done).careMonthlyFee = 500

        let clients = store.context.fetchAll(Client.self)
        let summary = EngagementService.careSummary(clients, now: TestDates.now, calendar: calendar)
        XCTAssertEqual(summary.clientCount, 2)
        XCTAssertEqual(summary.monthlyRevenue, 249)
        XCTAssertEqual(summary.upcomingRenewals.map(\.company), ["Bar", "Hotel"], "past renewals are left out")

        let plan = ReminderPlanner.plan(for: clients, morning: (8, 30), now: TestDates.now, calendar: calendar)
        let renewals = plan.items.filter { $0.identifier.contains(".renewal.") }
        XCTAssertEqual(renewals.count, 2)
        // 30 days ahead → 14 days before; 5 days ahead → tomorrow morning (today's 8:30 has passed).
        XCTAssertEqual(renewals.first { $0.title.contains("Hotel") }?.fireDate, calendar.at(hour: 8, minute: 30, on: TestDates.days(16)))
        XCTAssertEqual(renewals.first { $0.title.contains("Bar") }?.fireDate, calendar.at(hour: 8, minute: 30, on: TestDates.days(1)))
    }

    func testBackupKeepsNewFields() throws {
        let store = TestStore()
        let client = store.makeClient(stage: .done)
        client.engagement = .care
        client.careMonthlyFee = 120
        client.address = "ul. Długa 5, 35-001 Rzeszów"
        client.mapsURL = "https://maps.app.goo.gl/abc"
        client.callbackAt = TestDates.days(1)
        client.projectTasks = [ProjectTask(title: "Zdjęcia", isDone: true)]
        client.domainRenewal = TestDates.days(40)
        let backup = BackupService(context: store.context, calendar: calendar, now: { TestDates.now })
        let data = try backup.exportData()

        let restored = TestStore()
        try BackupService(context: restored.context).importData(data)
        let copy = try XCTUnwrap(restored.context.fetchAll(Client.self).first)
        XCTAssertEqual(copy.engagement, .care)
        XCTAssertEqual(copy.careMonthlyFee, 120)
        XCTAssertEqual(copy.address, "ul. Długa 5, 35-001 Rzeszów")
        XCTAssertEqual(copy.mapsURL, "https://maps.app.goo.gl/abc")
        XCTAssertEqual(copy.callbackAt, TestDates.days(1))
        XCTAssertEqual(copy.projectTasks.map(\.title), ["Zdjęcia"])
        XCTAssertEqual(copy.domainRenewal, TestDates.days(40))
    }

    func testTemplateAliases() {
        let context = TemplateContext(person: "Anna", company: "Pizzeria Roma", website: "roma.pl")
        XCTAssertEqual(TemplateRenderer.render("{imie}, {nazwa_firmy} – {strona}", with: context), "Anna, Pizzeria Roma – roma.pl")
    }

    func testCreatingFromMapsWritesHistoryAndAddress() {
        let store = TestStore()
        var draft = ClientDraft()
        draft.company = "Pizzeria Roma"
        draft.address = "ul. Długa 5, 35-001 Rzeszów"
        draft.website = "roma.pl"
        draft.mapsURL = "https://maps.app.goo.gl/abc"
        draft.historyNote = "Dodano z Map"
        let client = store.clientService().create(from: draft)
        XCTAssertEqual(client.stage, .new)
        XCTAssertEqual(client.address, "ul. Długa 5, 35-001 Rzeszów")
        XCTAssertEqual(client.website, "roma.pl")
        XCTAssertEqual(client.activities.map(\.text), ["Dodano z Map"])
    }
}
