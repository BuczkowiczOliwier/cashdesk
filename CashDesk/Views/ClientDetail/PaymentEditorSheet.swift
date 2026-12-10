import SwiftData
import SwiftUI

/// Add or edit one payment.
struct PaymentEditorSheet: View {
    enum Mode: Identifiable {
        case new
        case edit(Payment)

        var id: String {
            switch self {
            case .new: "new"
            case .edit(let payment): payment.id.uuidString
            }
        }
    }

    let client: Client
    let mode: Mode
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var label = ""
    @State private var amount: Double = 0
    @State private var dueDate = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(isEditing ? "Edytuj płatność" : "Nowa płatność")
                .font(.title3.weight(.semibold))

            Form {
                TextField("Nazwa", text: $label, prompt: Text("np. Zaliczka 50%"))
                TextField("Kwota (zł)", value: $amount, format: .number.locale(Formatters.locale).precision(.fractionLength(0...2)))
                    .monospacedDigit()
                DatePicker("Termin", selection: $dueDate, displayedComponents: .date)
                    .environment(\.locale, Formatters.locale)
            }
            .formStyle(.columns)

            if client.value > 0 && !isEditing {
                HStack(spacing: 6) {
                    Text("Szybko:").font(.caption).foregroundStyle(.secondary)
                    Button("50% wartości") { amount = (client.value / 2).rounded() }
                        .buttonStyle(.chip)
                    Button("Reszta do zapłaty") { amount = max(0, client.value - client.paymentsTotal) }
                        .buttonStyle(.chip)
                }
            }

            HStack {
                Spacer()
                Button("Anuluj") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isEditing ? "Zapisz" : "Dodaj") { save() }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
                    .disabled(amount <= 0)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 380)
        .onAppear(perform: load)
    }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private func load() {
        switch mode {
        case .new:
            let calendar = Calendar.current
            label = client.payments.isEmpty ? PaymentService.depositLabel : "Płatność"
            amount = max(0, client.value - client.paymentsTotal)
            dueDate = calendar.adding(days: 7, to: calendar.startOfDay(for: .now))
        case .edit(let payment):
            label = payment.label
            amount = payment.amount
            dueDate = payment.dueDate
        }
    }

    private func save() {
        let service = PaymentService(context: context)
        withAnimation(Theme.snappy) {
            switch mode {
            case .new: service.addPayment(to: client, label: label, amount: amount, dueDate: dueDate)
            case .edit(let payment): service.update(payment, label: label, amount: amount, dueDate: dueDate)
            }
        }
        dismiss()
    }
}
