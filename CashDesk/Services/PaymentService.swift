import Foundation
import SwiftData

/// Payment plan rules: default 50/50 plan, paying and editing installments.
struct PaymentService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    static let depositLabel = "Zaliczka 50%"
    static let finalLabel = "Płatność końcowa"
    static let finalPaymentDays = 21

    /// Creates „Zaliczka 50%” (due today) and „Płatność końcowa” (due in 21 days)
    /// when the client has no payments and a non-zero value. Returns the number of created payments.
    @discardableResult
    func createDefaultPlanIfNeeded(for client: Client) -> Int {
        guard client.payments.isEmpty, client.value > 0 else { return 0 }
        let today = calendar.startOfDay(for: now())
        let deposit = (client.value / 2).rounded()
        context.add(Payment(label: Self.depositLabel, amount: deposit, dueDate: today), to: client)
        context.add(
            Payment(
                label: Self.finalLabel,
                amount: client.value - deposit,
                dueDate: calendar.adding(days: Self.finalPaymentDays, to: today)
            ),
            to: client
        )
        return 2
    }

    @discardableResult
    func addPayment(to client: Client, label: String, amount: Double, dueDate: Date) -> Payment {
        let payment = context.add(
            Payment(label: label.trimmed.isEmpty ? "Płatność" : label.trimmed, amount: max(0, amount), dueDate: calendar.startOfDay(for: dueDate)),
            to: client
        )
        client.updatedAt = now()
        return payment
    }

    func update(_ payment: Payment, label: String, amount: Double, dueDate: Date) {
        payment.label = label.trimmed.isEmpty ? "Płatność" : label.trimmed
        payment.amount = max(0, amount)
        payment.dueDate = calendar.startOfDay(for: dueDate)
        payment.client?.updatedAt = now()
    }

    /// Marks a payment paid / unpaid and writes a system entry to the client history.
    func setPaid(_ payment: Payment, _ isPaid: Bool) {
        guard payment.isPaid != isPaid else { return }
        let date = now()
        payment.isPaid = isPaid
        payment.paidAt = isPaid ? date : nil
        guard let client = payment.client else { return }
        let amount = Formatters.currency(payment.amount)
        let text = isPaid
            ? "Wpłata: \(amount) (\(payment.label))"
            : "Cofnięto wpłatę: \(amount) (\(payment.label))"
        context.add(Activity(type: .system, text: text, date: date), to: client)
        client.updatedAt = date
    }

    func delete(_ payment: Payment) {
        payment.client?.updatedAt = now()
        context.remove(payment)
        try? context.save()
    }
}
