import XCTest
import SwiftData
@testable import CashDesk

/// Calling mode: today's queue, the session and the effects of each outcome (with undo).
final class CallModeTests: XCTestCase {
    private var calendar: Calendar { TestDates.calendar }

    private func outcomes(_ store: TestStore, now: Date = TestDates.now) -> CallOutcomeService {
        CallOutcomeService(context: store.context, calendar: TestDates.calendar, now: { now })
    }

    // MARK: Queue

    func testQueueOrderCallbacksThenDueFollowUpsThenNewLeads() {
        let store = TestStore()
        let late = store.makeClient("Oddzwonić 16", stage: .contacted, nextDate: TestDates.days(0))
        late.callbackAt = calendar.at(hour: 16, on: TestDates.now)
        let early = store.makeClient("Oddzwonić 9", stage: .contacted, nextDate: TestDates.days(0))
        early.callbackAt = calendar.at(hour: 9, on: TestDates.now)
        let tomorrow = store.makeClient("Oddzwonić jutro", stage: .contacted, nextDate: TestDates.days(1))
        tomorrow.callbackAt = calendar.at(hour: 10, on: TestDates.days(1))
        store.makeClient("Zaległy", stage: .contacted, nextDate: TestDates.days(-3))
        store.makeClient("Dziś", stage: .new, nextDate: TestDates.days(0))
        store.makeClient("Za tydzień", stage: .new, nextDate: TestDates.days(7))
        store.makeClient("Nowy bez terminu", stage: .new)
        let talked = store.makeClient("Nowy po rozmowie", stage: .new)
        store.context.add(Activity(type: .call, text: "Rozmowa", date: TestDates.days(-1)), to: talked)
        store.makeClient("Przegrany", stage: .lost, nextDate: TestDates.days(0))
        store.makeClient("Wygrany", stage: .inProgress, nextDate: TestDates.days(0))
        let realization = store.makeClient("Realizacja", stage: .offer, nextDate: TestDates.days(0))
        realization.engagement = .realization
        let care = store.makeClient("Opieka", stage: .new)
        care.engagement = .care

        let queue = CallQueueService.queue(for: store.context.fetchAll(Client.self), now: TestDates.now, calendar: calendar)
        let names = queue.compactMap { entry in store.context.fetchAll(Client.self).first { $0.id == entry.clientID }?.company }

        XCTAssertEqual(names, ["Oddzwonić 9", "Oddzwonić 16", "Zaległy", "Dziś", "Nowy bez terminu"])
        XCTAssertEqual(queue.first?.reason, .callback(calendar.at(hour: 9, on: TestDates.now)))
        XCTAssertEqual(queue.last?.reason, .new)
    }

    // MARK: Session

    func testSessionProgressSkipUndoAndSummary() {
        let a = UUID(), b = UUID(), c = UUID()
        var session = CallSession(queue: [a, b, c, a])
        XCTAssertEqual(session.total, 3, "a repeated client is called once")
        XCTAssertEqual(session.position, 1)
        XCTAssertEqual(session.current, a)

        session.skip()
        XCTAssertEqual(session.current, b)
        XCTAssertEqual(session.pending, [b, c, a])

        session.record(.noAnswer, undo: token(b))
        session.record(.interested, undo: token(c))
        XCTAssertEqual(session.position, 3)
        XCTAssertEqual(session.current, a)

        let undone = session.undoLast()
        XCTAssertEqual(undone?.clientID, c)
        XCTAssertEqual(session.current, c, "undo shows the previous company again")

        session.record(.callBack, undo: token(c))
        session.record(.notInterested, undo: token(a))
        XCTAssertTrue(session.isFinished)
        XCTAssertEqual(session.position, 3)
        XCTAssertEqual(session.progress, 1)
        XCTAssertEqual(session.summary, CallSession.Summary(calls: 3, noAnswer: 1, callBack: 1, interested: 0, notInterested: 1))
    }

    func testEmptyQueueShowsNoProgress() {
        let session = CallSession(queue: [])
        XCTAssertEqual(session.total, 0)
        XCTAssertEqual(session.progress, 0)
        XCTAssertTrue(session.isFinished)
    }

    func testRecordingForAnotherClientThanTheCurrentOneIsIgnored() {
        let a = UUID(), b = UUID()
        var session = CallSession(queue: [a, b])
        session.record(.noAnswer, undo: token(b))
        XCTAssertEqual(session.current, a)
        XCTAssertTrue(session.results.isEmpty)
    }

    // MARK: Outcomes

    func testNoAnswerSchedulesNextWorkingDayAndCountsAttempts() {
        let store = TestStore()
        let client = store.makeClient("Piekarnia", stage: .new, nextDate: TestDates.days(0))
        // Friday 13 November → Monday 16 November.
        let friday = TestDates.date(2026, 11, 13, hour: 11)
        outcomes(store, now: friday).noAnswer(client)
        XCTAssertEqual(client.nextDate, TestDates.date(2026, 11, 16, hour: 0))
        XCTAssertEqual(client.callAttempts, 1)
        XCTAssertEqual(client.stage, .new, "an unanswered call is not a conversation")

        outcomes(store, now: TestDates.date(2026, 11, 16, hour: 11)).noAnswer(client, note: "Poczta głosowa")
        XCTAssertEqual(client.nextDate, TestDates.date(2026, 11, 17, hour: 0))
        XCTAssertEqual(client.callAttempts, 2)
        let entry = client.sortedActivities.first
        XCTAssertEqual(entry?.type, .call)
        XCTAssertTrue(entry?.text.hasPrefix("Wynik: Nie odebrał · próba 2") ?? false, entry?.text ?? "")
        XCTAssertTrue(entry?.text.hasSuffix("\nPoczta głosowa") ?? false)
    }

    func testNextWorkingDaySkipsWeekend() {
        let saturday = TestDates.date(2026, 11, 14)
        let sunday = TestDates.date(2026, 11, 15)
        let monday = TestDates.date(2026, 11, 16, hour: 0)
        XCTAssertEqual(CallOutcomeService.nextWorkingDay(after: saturday, calendar: calendar), monday)
        XCTAssertEqual(CallOutcomeService.nextWorkingDay(after: sunday, calendar: calendar), monday)
        XCTAssertEqual(CallOutcomeService.nextWorkingDay(after: monday, calendar: calendar), TestDates.date(2026, 11, 17, hour: 0))
    }

    func testCallBackSetsExactTimeAndMovesNewLeadForward() {
        let store = TestStore()
        let client = store.makeClient(stage: .new)
        client.callAttempts = 2
        let when = calendar.at(hour: 10, on: TestDates.days(1))
        outcomes(store).callBack(client, at: when, note: "Szef wraca jutro")

        XCTAssertEqual(client.callbackAt, when)
        XCTAssertEqual(client.nextDate, calendar.startOfDay(for: when))
        XCTAssertEqual(client.nextAction, "Oddzwonić o 10:00 – Szef wraca jutro")
        XCTAssertEqual(client.callAttempts, 0)
        XCTAssertEqual(client.stage, .contacted)
        XCTAssertTrue(client.activities.contains { $0.type == .call && $0.text.contains("termin: jutro, 10:00") })
    }

    func testInterestedMovesToOfferSentAndPlansCall() {
        let store = TestStore()
        let client = store.makeClient(stage: .new)
        outcomes(store).interested(client, offerName: "Oferta")
        XCTAssertEqual(client.stage, .offer)
        XCTAssertTrue(client.activities.contains { $0.type == .offer && $0.text == "Wysłano ofertę: Oferta" })
        XCTAssertEqual(client.nextAction, TemplateKind.offer.followUpAction)
        XCTAssertEqual(client.nextDate, calendar.startOfDay(for: TestDates.days(2)))
    }

    func testNotInterestedMarksLostWithReasonAndDetail() {
        let store = TestStore()
        let client = store.makeClient(stage: .contacted, nextDate: TestDates.days(0))
        outcomes(store).notInterested(client, reason: .other, detail: "Zamyka firmę")
        XCTAssertEqual(client.stage, .lost)
        XCTAssertEqual(client.lostReason, .other)
        XCTAssertEqual(client.lostReasonNote, "Zamyka firmę")
        XCTAssertNil(client.nextDate)
        XCTAssertTrue(client.activities.contains { $0.type == .call && $0.text.contains("powód: Zamyka firmę") })

        let other = store.makeClient("Ma stronę", stage: .new)
        outcomes(store).notInterested(other, reason: .hasWebsite)
        XCTAssertEqual(other.lostReason, .hasWebsite)
        XCTAssertNil(other.lostReasonNote)
    }

    func testUndoRestoresClientAndRemovesHistory() {
        let store = TestStore()
        let client = store.makeClient(stage: .new, nextDate: TestDates.days(-1))
        client.nextAction = "Pierwszy kontakt"
        let before = ClientCallSnapshot(client)
        let entries = client.activities.count
        let service = outcomes(store)

        let lost = service.notInterested(client, reason: .tooExpensive)
        XCTAssertEqual(client.stage, .lost)
        service.undo(lost, on: client)
        XCTAssertEqual(ClientCallSnapshot(client), before)
        XCTAssertEqual(client.activities.count, entries)

        let offer = service.interested(client, offerName: "Oferta")
        service.undo(offer, on: client)
        XCTAssertEqual(ClientCallSnapshot(client), before)
        XCTAssertEqual(client.activities.count, entries)
    }

    func testCallbackPresets() {
        let morning = calendar.at(hour: 9, minute: 7, on: TestDates.date(2026, 11, 18))  // Wednesday
        XCTAssertEqual(CallbackPreset.inAnHour.date(now: morning, calendar: calendar), calendar.at(hour: 10, minute: 10, on: morning))
        XCTAssertEqual(CallbackPreset.today16.date(now: morning, calendar: calendar), calendar.at(hour: 16, on: morning))
        XCTAssertNil(CallbackPreset.today16.date(now: calendar.at(hour: 17, on: morning), calendar: calendar))
        XCTAssertEqual(CallbackPreset.tomorrow10.date(now: morning, calendar: calendar), calendar.at(hour: 10, on: TestDates.date(2026, 11, 19)))
        XCTAssertEqual(CallbackPreset.monday10.date(now: morning, calendar: calendar), calendar.at(hour: 10, on: TestDates.date(2026, 11, 23)))
    }

    // MARK: Reminders

    func testCallbackNotificationAtExactTime() {
        let store = TestStore()
        let client = store.makeClient("Oddzwoń", stage: .contacted, nextDate: TestDates.days(1))
        client.phone = "+48 600 100 200"
        client.callbackAt = calendar.at(hour: 10, on: TestDates.days(1))
        let plan = ReminderPlanner.plan(for: [client], morning: (8, 30), now: TestDates.now, calendar: calendar)
        let callback = plan.items.first { $0.identifier.contains(".callback.") }
        XCTAssertEqual(callback?.fireDate, client.callbackAt)
        XCTAssertEqual(callback?.title, "Oddzwoń: Oddzwoń")
        XCTAssertFalse(plan.items.contains { $0.identifier.contains(".client.") }, "the exact callback replaces the morning reminder")
    }

    private func token(_ id: UUID) -> CallUndoToken {
        let client = Client(company: "x")
        return CallUndoToken(clientID: id, snapshot: ClientCallSnapshot(client), createdActivityIDs: [])
    }
}
