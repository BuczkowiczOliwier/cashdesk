import XCTest
import SwiftData
@testable import CashDesk

final class SampleDataTests: XCTestCase {
    func testSampleDataCoversEveryStageAndTwelveMonths() {
        let store = TestStore()
        let clients = SampleDataService(context: store.context, calendar: TestDates.calendar, now: TestDates.now).load()

        XCTAssertGreaterThanOrEqual(clients.count, 15)
        XCTAssertEqual(Set(clients.map(\.stage)), Set(PipelineStage.allCases))

        let revenue = MetricsService.monthlyRevenue(clients: clients, months: 12, now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertGreaterThanOrEqual(revenue.filter { $0.amount > 0 }.count, 6)

        let activity = StatisticsService.dailyActivity(clients: clients, now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertGreaterThanOrEqual(activity.filter { $0.count > 0 }.count, 10)

        let sections = TaskService.sections(for: clients, now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertFalse(sections.overdue.isEmpty)
        XCTAssertFalse(sections.today.isEmpty)
        XCTAssertGreaterThan(MetricsService.dashboard(clients: clients, now: TestDates.now, calendar: TestDates.calendar).overduePaymentsCount, 0)

        for client in clients where client.stage.isWon {
            XCTAssertNotNil(client.wonAt, client.company)
        }
        XCTAssertTrue(clients.allSatisfy { $0.reachedStages.contains(.new) })
    }
}
