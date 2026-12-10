import XCTest
import SwiftData
@testable import CashDesk

final class ReminderPlannerTests: XCTestCase {
    func testMorningSummariesAndClientReminders() {
        let store = TestStore()
        let calendar = TestDates.calendar
        let overdue = store.makeClient("Zaległy", nextDate: TestDates.days(-2))
        overdue.nextAction = "Zadzwonić"
        store.makeClient("Jutro", nextDate: TestDates.days(1))
        store.makeClient("Przegrany", stage: .lost, nextDate: TestDates.days(1))
        let clients = store.context.fetchAll(Client.self)

        // 07:00 – today's 08:30 summary has not fired yet.
        let morning = calendar.at(hour: 7, on: TestDates.now)
        let plan = ReminderPlanner.plan(for: clients, morning: (8, 30), now: morning, calendar: calendar)

        let summaries = plan.items.filter { $0.identifier.contains(".summary.") }
        // Unhandled steps stay due, so later mornings count them too (the plan is rebuilt on every change).
        XCTAssertEqual(summaries.count, ReminderPlanner.summaryDays)
        XCTAssertEqual(summaries[0].body, "Masz 1 follow-up na dziś. Powodzenia!")
        XCTAssertEqual(summaries[1].body, "Masz 2 follow-upy na dziś. Powodzenia!")
        XCTAssertEqual(summaries.first?.fireDate, calendar.at(hour: 8, minute: 30, on: TestDates.now))

        let reminders = plan.items.filter { $0.identifier.contains(".client.") }
        XCTAssertEqual(reminders.map(\.title), ["Jutro"], "past and lost reminders are skipped")
        XCTAssertEqual(reminders.first?.fireDate, calendar.at(hour: 9, minute: 30, on: TestDates.days(1)))
    }

    func testTodaysSummarySkippedAfterMorningAndEmptyDataPlansNothing() {
        let store = TestStore()
        store.makeClient(nextDate: TestDates.days(-1))
        let plan = ReminderPlanner.plan(for: store.context.fetchAll(Client.self), morning: (8, 0), now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertEqual(plan.items.count, ReminderPlanner.summaryDays - 1, "12:00 is after today's 08:00 summary")
        XCTAssertTrue(plan.items.allSatisfy { $0.fireDate > TestDates.now })

        let empty = ReminderPlanner.plan(for: [], morning: (8, 0), now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertTrue(empty.items.isEmpty)
    }
}
