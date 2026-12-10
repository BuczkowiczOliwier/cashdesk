import XCTest
import SwiftData
@testable import CashDesk

final class StatisticsServiceTests: XCTestCase {
    func testFunnelCountsReachedStagesEvenAfterLoss() {
        let store = TestStore()
        let service = store.clientService()
        let lost = store.makeClient("Lost", stage: .new)
        service.changeStage(lost, to: .negotiation)
        service.changeStage(lost, to: .lost, lostReason: .tooExpensive)
        let won = store.makeClient("Won", stage: .new)
        service.changeStage(won, to: .done)
        store.makeClient("Fresh", stage: .new)

        let funnel = StatisticsService.funnel(clients: store.context.fetchAll(Client.self))
        XCTAssertEqual(funnel.map(\.count), [3, 2, 2, 2, 1, 1])
        XCTAssertEqual(funnel.first?.rate ?? 0, 1, accuracy: 0.001)
    }

    func testSummaryAveragesAndConversion() {
        let store = TestStore()
        let service = store.clientService()
        let a = store.makeClient("A", stage: .negotiation, value: 2_000)
        let b = store.makeClient("B", stage: .negotiation, value: 4_000)
        let c = store.makeClient("C", stage: .offer, value: 1_000)
        service.changeStage(a, to: .inProgress)
        service.changeStage(b, to: .done)
        service.changeStage(c, to: .lost)
        a.payments.first?.isPaid = true
        a.payments.first?.paidAt = TestDates.now

        let summary = StatisticsService.summary(clients: [a, b, c], now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertEqual(summary.wonCount, 2)
        XCTAssertEqual(summary.lostCount, 1)
        XCTAssertEqual(summary.conversionRate ?? 0, 2.0 / 3.0, accuracy: 0.001)
        XCTAssertEqual(summary.averageDealValue, 3_000)
        XCTAssertEqual(summary.averageDaysToWin ?? 0, 30, accuracy: 0.001)
        XCTAssertEqual(summary.earnedThisYear, 1_000)
        XCTAssertEqual(summary.earnedTotal, 1_000)
        XCTAssertEqual(summary.clientCount, 3)
    }

    func testSourcesRankedByWonValue() {
        let store = TestStore()
        store.makeClient("A", stage: .done, value: 3_000, source: .referral)
        store.makeClient("B", stage: .lost, value: 9_000, source: .referral)
        store.makeClient("C", stage: .inProgress, value: 7_500, source: .googleMaps)
        store.makeClient("D", stage: .new, value: 1_000, source: .facebook)

        let sources = StatisticsService.sources(clients: store.context.fetchAll(Client.self))
        XCTAssertEqual(sources.map(\.source), [.googleMaps, .referral, .facebook])
        XCTAssertEqual(sources[1].wonCount, 1)
        XCTAssertEqual(sources[1].totalCount, 2)
    }

    func testDailyActivityCoversFourteenDays() {
        let store = TestStore()
        let client = store.makeClient()
        store.context.add(Activity(type: .call, text: "", date: TestDates.days(0, hour: 8)), to: client)
        store.context.add(Activity(type: .email, text: "", date: TestDates.days(-13)), to: client)
        store.context.add(Activity(type: .email, text: "", date: TestDates.days(-14)), to: client)
        store.context.add(Activity(type: .note, text: "", date: TestDates.days(-1)), to: client)

        let days = StatisticsService.dailyActivity(clients: [client], days: 14, now: TestDates.now, calendar: TestDates.calendar)
        XCTAssertEqual(days.count, 14)
        XCTAssertEqual(days.first?.count, 1)
        XCTAssertEqual(days.last?.count, 1)
        XCTAssertEqual(days.reduce(0) { $0 + $1.count }, 2)
    }

    func testLostReasonsAndPackages() {
        let store = TestStore()
        let a = store.makeClient("A", stage: .lost); a.lostReason = .tooExpensive
        let b = store.makeClient("B", stage: .lost); b.lostReason = .tooExpensive
        let c = store.makeClient("C", stage: .lost); c.lostReason = .noNeed
        let d = store.makeClient("D", stage: .done); d.packageName = "Wizytówka"
        let e = store.makeClient("E", stage: .inProgress)
        let clients = [a, b, c, d, e]

        XCTAssertEqual(StatisticsService.lostReasons(clients: clients), [
            CountItem(label: "Za drogo", count: 2), CountItem(label: "Brak potrzeby", count: 1)
        ])
        XCTAssertEqual(StatisticsService.packagesSold(clients: clients).map(\.label), ["Bez pakietu", "Wizytówka"])
    }
}
