import XCTest
import SwiftData
@testable import CashDesk

final class PipelineBoardTests: XCTestCase {
    func testColumnsInStageOrderWithSumsAndSorting() {
        let store = TestStore()
        store.makeClient("Później", stage: .offer, value: 1_000, nextDate: TestDates.days(5))
        store.makeClient("Wcześniej", stage: .offer, value: 2_000, nextDate: TestDates.days(1))
        store.makeClient("Bez daty", stage: .offer, value: 500)
        store.makeClient("Wygrany", stage: .done, value: 9_000)

        let columns = PipelineBoard.columns(for: store.context.fetchAll(Client.self))
        XCTAssertEqual(columns.map(\.stage), PipelineStage.allCases)
        let offer = columns[PipelineStage.offer.order]
        XCTAssertEqual(offer.clients.map(\.company), ["Wcześniej", "Później", "Bez daty"])
        XCTAssertEqual(offer.totalValue, 3_500)
        XCTAssertEqual(columns[PipelineStage.new.order].count, 0)
    }

    func testPaymentProgress() {
        let store = TestStore()
        let client = store.makeClient(stage: .inProgress)
        XCTAssertEqual(PipelineBoard.paymentProgress(for: client), .noPlan)
        let first = store.addPayment(to: client, amount: 500, due: TestDates.now)
        store.addPayment(to: client, amount: 500, due: TestDates.now)
        XCTAssertEqual(PipelineBoard.paymentProgress(for: client), .unpaid)
        first.isPaid = true
        XCTAssertEqual(PipelineBoard.paymentProgress(for: client), .partial(fraction: 0.5))
        XCTAssertTrue(PaymentProgress.partial(fraction: 0.5).title.hasPrefix("Wpłacono 50"))
        client.payments.forEach { $0.isPaid = true }
        XCTAssertEqual(PipelineBoard.paymentProgress(for: client).title, "Opłacone")
    }
}
