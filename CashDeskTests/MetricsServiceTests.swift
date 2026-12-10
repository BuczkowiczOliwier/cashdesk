import XCTest
import SwiftData
@testable import CashDesk

final class MetricsServiceTests: XCTestCase {
    private let calendar = TestDates.calendar

    func testWeightedForecastUsesStageProbabilities() {
        let store = TestStore()
        store.makeClient("A", stage: .new, value: 1_000)          // 100
        store.makeClient("B", stage: .contacted, value: 1_000)    // 200
        store.makeClient("C", stage: .offer, value: 1_000)        // 400
        store.makeClient("D", stage: .negotiation, value: 2_000)  // 1300
        store.makeClient("E", stage: .inProgress, value: 9_000)   // not open
        store.makeClient("F", stage: .lost, value: 9_000)

        let metrics = MetricsService.dashboard(clients: store.context.fetchAll(Client.self), now: TestDates.now, calendar: calendar)
        XCTAssertEqual(metrics.weightedForecast, 2_000, accuracy: 0.001)
        XCTAssertEqual(metrics.pipelineValue, 5_000)
        XCTAssertEqual(metrics.activeClients, 5)
        XCTAssertEqual(metrics.conversionRate ?? -1, 0.5, accuracy: 0.001)
    }

    func testEarnedThisMonthAndChangeVersusLastMonth() {
        let store = TestStore()
        let client = store.makeClient(stage: .inProgress)
        store.addPayment(to: client, amount: 3_000, due: TestDates.days(-2), paidAt: TestDates.date(2026, 11, 3))
        store.addPayment(to: client, amount: 2_000, due: TestDates.days(-30), paidAt: TestDates.date(2026, 10, 20))
        store.addPayment(to: client, amount: 999, due: TestDates.days(-400), paidAt: TestDates.date(2025, 11, 3))
        store.addPayment(to: client, amount: 500, due: TestDates.days(-1))
        store.addPayment(to: client, amount: 700, due: TestDates.days(5))

        let metrics = MetricsService.dashboard(clients: [client], now: TestDates.now, calendar: calendar)
        XCTAssertEqual(metrics.earnedThisMonth, 3_000)
        XCTAssertEqual(metrics.earnedLastMonth, 2_000)
        XCTAssertEqual(metrics.monthOverMonthChange ?? 0, 0.5, accuracy: 0.0001)
        XCTAssertEqual(metrics.unpaidTotal, 1_200)
        XCTAssertEqual(metrics.overduePaymentsTotal, 500)
        XCTAssertEqual(metrics.overduePaymentsCount, 1)
    }

    func testEmptyDataProducesZerosAndNoPercentages() {
        let metrics = MetricsService.dashboard(clients: [], now: TestDates.now, calendar: calendar)
        XCTAssertEqual(metrics, DashboardMetrics())
        XCTAssertNil(metrics.monthOverMonthChange)
        XCTAssertNil(metrics.conversionRate)
    }

    func testMonthlyRevenueBucketsEndWithCurrentMonth() {
        let store = TestStore()
        let client = store.makeClient(stage: .done)
        store.addPayment(to: client, amount: 1_000, due: TestDates.now, paidAt: TestDates.date(2026, 11, 2))
        store.addPayment(to: client, amount: 400, due: TestDates.now, paidAt: TestDates.date(2026, 9, 30, hour: 23))
        store.addPayment(to: client, amount: 600, due: TestDates.now, paidAt: TestDates.date(2026, 9, 1, hour: 1))
        store.addPayment(to: client, amount: 5_000, due: TestDates.now, paidAt: TestDates.date(2026, 1, 1))

        let months = MetricsService.monthlyRevenue(clients: [client], months: 6, now: TestDates.now, calendar: calendar)
        XCTAssertEqual(months.count, 6)
        XCTAssertEqual(months.last?.month, TestDates.date(2026, 11, 1, hour: 0))
        XCTAssertEqual(months.first?.month, TestDates.date(2026, 6, 1, hour: 0))
        XCTAssertEqual(months.map(\.amount), [0, 0, 0, 1_000, 0, 1_000])
        XCTAssertTrue(MetricsService.monthlyRevenue(clients: [client], months: 0, now: TestDates.now, calendar: calendar).isEmpty)
    }

    func testContactsTodayCountsOnlyRealTouchpoints() {
        let store = TestStore()
        let client = store.makeClient()
        for type in [ActivityType.call, .email, .meeting, .offer, .note, .system] {
            store.context.add(Activity(type: type, text: "x", date: TestDates.days(0, hour: 9)), to: client)
        }
        store.context.add(Activity(type: .call, text: "wczoraj", date: TestDates.days(-1)), to: client)
        XCTAssertEqual(MetricsService.contactsToday(clients: [client], now: TestDates.now, calendar: calendar), 4)
    }

    func testRecentActivitiesAreNewestFirstAndLimited() {
        let store = TestStore()
        let client = store.makeClient()
        for offset in 0..<8 {
            store.context.add(Activity(type: .note, text: "\(offset)", date: TestDates.days(-offset)), to: client)
        }
        let recent = MetricsService.recentActivities(clients: [client], limit: 5)
        XCTAssertEqual(recent.map(\.text), ["0", "1", "2", "3", "4"])
    }
}
