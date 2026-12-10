import XCTest
import SwiftData
@testable import CashDesk

final class PaymentServiceTests: XCTestCase {
    func testMarkingPaidRecordsDateAndHistory() {
        let store = TestStore()
        let client = store.makeClient()
        let payment = store.addPayment(to: client, amount: 1_750, due: TestDates.days(-3))
        let service = store.paymentService()

        service.setPaid(payment, true)
        XCTAssertTrue(payment.isPaid)
        XCTAssertEqual(payment.paidAt, TestDates.now)
        XCTAssertEqual(client.paidAmount, 1_750)
        XCTAssertTrue(client.activities.contains { $0.isSystem && $0.text.normalizedSpaces == "Wpłata: 1750 zł (Rata)" })

        service.setPaid(payment, false)
        XCTAssertNil(payment.paidAt)
        XCTAssertEqual(client.activities.filter(\.isSystem).count, 2)
    }

    func testOverdueOnlyWhenUnpaidAndPastDue() {
        let store = TestStore()
        let client = store.makeClient()
        let past = store.addPayment(to: client, amount: 100, due: TestDates.days(-1))
        let today = store.addPayment(to: client, amount: 100, due: TestDates.days(0))
        let paid = store.addPayment(to: client, amount: 100, due: TestDates.days(-9), paidAt: TestDates.days(-9))
        let calendar = TestDates.calendar
        XCTAssertTrue(past.isOverdue(now: TestDates.now, calendar: calendar))
        XCTAssertFalse(today.isOverdue(now: TestDates.now, calendar: calendar))
        XCTAssertFalse(paid.isOverdue(now: TestDates.now, calendar: calendar))
    }

    func testDeletePaymentRemovesItFromClient() {
        let store = TestStore()
        let client = store.makeClient()
        let payment = store.addPayment(to: client, amount: 100, due: TestDates.now)
        store.paymentService().delete(payment)
        XCTAssertTrue(client.payments.isEmpty)
    }

    func testNegativeAmountIsClampedAndLabelDefaulted() {
        let store = TestStore()
        let client = store.makeClient()
        let payment = store.paymentService().addPayment(to: client, label: "  ", amount: -50, dueDate: TestDates.now)
        XCTAssertEqual(payment.amount, 0)
        XCTAssertEqual(payment.label, "Płatność")
    }
}
