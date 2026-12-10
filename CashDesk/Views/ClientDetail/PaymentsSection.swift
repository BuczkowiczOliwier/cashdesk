import SwiftData
import SwiftUI

/// Payment plan of the client: paid toggles, overdue markers, add / edit / delete.
struct PaymentsSection: View {
    let client: Client
    @Environment(\.modelContext) private var context
    @State private var editor: PaymentEditorSheet.Mode?

    var body: some View {
        let payments = client.sortedPayments
        InspectorSection(title: "Płatności", symbol: "banknote") {
            Button("Dodaj płatność", systemImage: "plus") {
                editor = .new
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .help("Dodaj płatność")
        } content: {
            if payments.isEmpty {
                Text(client.stage.isWon
                     ? "Brak płatności. Dodaj zaliczkę lub ratę."
                     : "Plan płatności (zaliczka 50% i płatność końcowa) utworzy się automatycznie po przejściu do „W realizacji”.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                PaymentSummary(paid: client.paidAmount, total: client.paymentsTotal)
                VStack(spacing: 0) {
                    ForEach(payments) { payment in
                        PaymentRow(payment: payment) { editor = .edit(payment) }
                        if payment.id != payments.last?.id { Divider() }
                    }
                }
            }
        }
        .sheet(item: $editor) { mode in
            PaymentEditorSheet(client: client, mode: mode)
        }
    }
}

private struct PaymentSummary: View {
    let paid: Double
    let total: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Wpłacono")
                    .foregroundStyle(.secondary)
                Text("\(Formatters.currency(paid)) / \(Formatters.currency(total))")
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Spacer()
                if total > 0 {
                    Text(Formatters.percent(paid / total))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(paid >= total ? Theme.paid : .secondary)
                }
            }
            .font(.callout)
            ProgressView(value: total > 0 ? min(paid / total, 1) : 0)
                .tint(Theme.brand)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PaymentRow: View {
    let payment: Payment
    let edit: () -> Void
    @Environment(\.modelContext) private var context
    @State private var confirmsDelete = false

    var body: some View {
        let isOverdue = payment.isOverdue()
        HStack(spacing: Theme.Spacing.s) {
            Toggle("Opłacone", isOn: paidBinding)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .help(payment.isPaid ? "Oznacz jako nieopłacone" : "Oznacz jako opłacone")

            VStack(alignment: .leading, spacing: 2) {
                Text(payment.label)
                    .fontWeight(.medium)
                    .strikethrough(payment.isPaid, color: .secondary)
                    .foregroundStyle(payment.isPaid ? HierarchicalShapeStyle.secondary : .primary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if payment.isPaid, let paidAt = payment.paidAt {
                        Text("Opłacono \(Formatters.shortDate(paidAt))")
                            .foregroundStyle(Theme.paid)
                    } else {
                        Text("Termin: \(Formatters.relativeDay(payment.dueDate))")
                            .foregroundStyle(isOverdue ? Theme.pastDue : .secondary)
                    }
                    if isOverdue {
                        TintedBadge(text: "Po terminie", symbol: "exclamationmark.circle.fill", tint: Theme.pastDue)
                    }
                }
                .font(.caption)
            }
            Spacer(minLength: 4)
            Text(Formatters.currency(payment.amount))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(payment.isPaid ? Theme.paid : .primary)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: edit)
        .contextMenu {
            Button("Edytuj…", systemImage: "pencil", action: edit)
            Button(payment.isPaid ? "Oznacz jako nieopłacone" : "Oznacz jako opłacone", systemImage: "checkmark.circle") {
                paidBinding.wrappedValue.toggle()
            }
            Divider()
            Button("Usuń płatność", systemImage: "trash", role: .destructive) { confirmsDelete = true }
        }
        .confirmationDialog("Usunąć płatność „\(payment.label)”?", isPresented: $confirmsDelete) {
            Button("Usuń", role: .destructive) {
                PaymentService(context: context).delete(payment)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(payment.label), \(Formatters.currency(payment.amount)), \(payment.isPaid ? "opłacone" : (isOverdue ? "po terminie" : "do zapłaty"))")
    }

    private var paidBinding: Binding<Bool> {
        Binding(
            get: { payment.isPaid },
            set: { isPaid in
                withAnimation(Theme.snappy) { PaymentService(context: context).setPaid(payment, isPaid) }
            }
        )
    }
}
