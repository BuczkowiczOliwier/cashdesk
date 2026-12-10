import XCTest
import SwiftData
@testable import CashDesk

final class TaskServiceTests: XCTestCase {
    func testBucketsOverdueTodayAndRollingWeek() {
        let store = TestStore()
        store.makeClient("Overdue", nextDate: TestDates.days(-2))
        store.makeClient("Today", nextDate: TestDates.days(0, hour: 23))
        store.makeClient("Week", nextDate: TestDates.days(7))
        store.makeClient("Later", nextDate: TestDates.days(8))
        store.makeClient("Lost", stage: .lost, nextDate: TestDates.days(-1))
        store.makeClient("None")

        let sections = TaskService.sections(for: store.context.fetchAll(Client.self), now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertEqual(sections.overdue.map(\.company), ["Overdue"])
        XCTAssertEqual(sections.today.map(\.company), ["Today"])
        XCTAssertEqual(sections.thisWeek.map(\.company), ["Week"])
        XCTAssertEqual(sections.dueCount, 2)
    }

    func testDueCountForTodayIncludesOverdue() {
        let store = TestStore()
        store.makeClient("A", nextDate: TestDates.days(-3))
        store.makeClient("B", nextDate: TestDates.days(0))
        store.makeClient("C", nextDate: TestDates.days(1))
        let clients = store.context.fetchAll(Client.self)
        let calendar = TestDates.calendar
        XCTAssertEqual(TaskService.dueCount(on: TestDates.now, clients: clients, now: TestDates.now, calendar: calendar), 2)
        XCTAssertEqual(TaskService.dueCount(on: TestDates.days(1), clients: clients, now: TestDates.now, calendar: calendar), 1)
    }

    func testScheduleSignatureChangesWithDates() {
        let store = TestStore()
        let client = store.makeClient(nextDate: TestDates.days(1))
        let before = TaskService.scheduleSignature(for: [client])
        client.nextDate = TestDates.days(2)
        XCTAssertNotEqual(before, TaskService.scheduleSignature(for: [client]))
    }
}
