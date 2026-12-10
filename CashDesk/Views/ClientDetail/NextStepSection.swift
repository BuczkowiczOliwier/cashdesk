import SwiftData
import SwiftUI

/// What to do next and when; red when overdue.
struct NextStepSection: View {
    @Bindable var client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    private struct QuickDate: Identifiable {
        let title: String
        let days: Int
        var id: Int { days }
    }

    private let quickDates = [
        QuickDate(title: "Dziś", days: 0), QuickDate(title: "Jutro", days: 1), QuickDate(title: "Za 3 dni", days: 3),
        QuickDate(title: "Za tydzień", days: 7), QuickDate(title: "Za 2 tyg.", days: 14)
    ]

    var body: some View {
        let isOverdue = client.isNextStepOverdue()
        InspectorSection(
            title: "Następny krok",
            symbol: isOverdue ? "exclamationmark.circle.fill" : "arrow.forward.circle",
            highlight: isOverdue ? Theme.overdue : nil
        ) {
            if let date = client.nextDate {
                Text(isOverdue ? "Zaległe – termin minął \(Formatters.daysDistance(date))" : Formatters.longDate(date).capitalizedFirstLetter)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(isOverdue ? Theme.overdue : .secondary)
            }
        } content: {
            TextField("Np. Zadzwonić w sprawie oferty", text: actionBinding, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)

            HStack(spacing: Theme.Spacing.xs) {
                DatePicker("Termin", selection: dateBinding, displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .environment(\.locale, Formatters.locale)
                if client.nextDate != nil {
                    Button("Usuń termin", systemImage: "xmark.circle.fill") {
                        ClientService(context: context).setNextStep(client, action: client.nextAction, date: nil)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Usuń termin")
                }
                Spacer(minLength: 0)
                Button {
                    withAnimation(Theme.snappy) { appState.completeNextStep(of: client, context: context) }
                } label: {
                    Label("Zrobione", systemImage: "checkmark")
                }
                .buttonStyle(.brand)
                .disabled(client.nextAction.trimmed.isEmpty && client.nextDate == nil)
                .help("Zapisz w historii i wyczyść następny krok")
            }

            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(quickDates) { option in
                    Button(option.title) { setDate(daysFromToday: option.days) }
                        .buttonStyle(.chip(isSelected(option.days) ? Theme.brandText : .secondary))
                        .help("Ustaw termin: \(option.title.lowercased())")
                }
            }
        }
    }

    private var actionBinding: Binding<String> {
        Binding(
            get: { client.nextAction },
            set: { client.nextAction = $0; client.touchIfStale() }
        )
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { client.nextDate ?? Calendar.current.startOfDay(for: .now) },
            set: { ClientService(context: context).setNextStep(client, action: client.nextAction, date: $0) }
        )
    }

    private func setDate(daysFromToday days: Int) {
        let calendar = Calendar.current
        let date = calendar.adding(days: days, to: calendar.startOfDay(for: .now))
        let action = client.nextAction.trimmed.isEmpty ? "Follow-up" : client.nextAction
        withAnimation(Theme.snappy) {
            ClientService(context: context).setNextStep(client, action: action, date: date)
        }
    }

    private func isSelected(_ days: Int) -> Bool {
        guard let date = client.nextDate else { return false }
        return Calendar.current.daysBetween(.now, date) == days
    }
}
