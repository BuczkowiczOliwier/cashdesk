import SwiftData
import SwiftUI

/// Five segments „Brief / materiały → … → Opublikowana”; one click sets the phase.
/// Reaching „Opublikowana” calls `onPublished` so the screen can offer Opieka.
struct ProjectPhaseBar: View {
    let client: Client
    var onPublished: () -> Void = {}
    @Environment(\.modelContext) private var context

    var body: some View {
        let current = client.projectPhase
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Theme.Spacing.xs) {
                Label(current.title, systemImage: current.symbol)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(PipelineStage.inProgress.color)
                    .lineLimit(1)
                Text("\(current.order + 1) / \(ProjectPhase.allCases.count)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let next = current.next {
                    Button {
                        set(next)
                    } label: {
                        Label(next.title, systemImage: "arrow.right")
                            .labelStyle(.titleAndIcon)
                            .lineLimit(1)
                    }
                    .buttonStyle(.chip(Theme.brandText))
                    .help("Następny etap: \(next.title)")
                }
            }
            HStack(spacing: 3) {
                ForEach(ProjectPhase.allCases) { phase in
                    PhaseSegment(phase: phase, isDone: phase.order <= current.order, isCurrent: phase == current) {
                        set(phase)
                    }
                }
            }
        }
    }

    private func set(_ phase: ProjectPhase) {
        let published = withAnimation(Theme.snappy) {
            EngagementService(context: context).setPhase(phase, for: client)
        }
        if published { onPublished() }
    }
}

private struct PhaseSegment: View {
    let phase: ProjectPhase
    let isDone: Bool
    let isCurrent: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(fill)
                .frame(height: 8)
                .frame(maxWidth: .infinity)
                .frame(height: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(phase.title)
        .accessibilityLabel(phase.title)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
    }

    private var fill: Color {
        let tint = PipelineStage.inProgress.color
        if isHovering { return tint.opacity(isDone ? 0.8 : 0.45) }
        return isDone ? tint : Color.primary.opacity(0.08)
    }
}

/// „Czeka / Zaliczka / Zapłacone w całości” – reads and writes the client's payment plan.
struct PaymentStatusMenu: View {
    let client: Client
    @Environment(\.modelContext) private var context

    var body: some View {
        let status = EngagementService.paymentStatus(for: client)
        Menu {
            ForEach(ProjectPaymentStatus.allCases) { option in
                Button {
                    withAnimation(Theme.snappy) {
                        EngagementService(context: context).setPaymentStatus(option, for: client)
                    }
                } label: {
                    if option == status {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            TintedBadge(text: status.title, symbol: status.symbol, tint: tint(for: status))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(!EngagementService.canSetPaymentStatus(for: client))
        .help(EngagementService.canSetPaymentStatus(for: client)
              ? "Status płatności – zmienia wpłaty w planie płatności klienta"
              : "Najpierw wpisz kwotę projektu")
    }

    private func tint(for status: ProjectPaymentStatus) -> Color {
        switch status {
        case .waiting: Theme.today
        case .deposit: Theme.upcoming
        case .paidInFull: Theme.paid
        }
    }
}

/// Deadline capsule: red when overdue, orange when less than 3 days are left.
struct DeadlineBadge: View {
    let date: Date?

    var body: some View {
        let status = EngagementService.deadlineStatus(date)
        if let date {
            TintedBadge(
                text: "Termin: \(Formatters.relativeDay(date))",
                symbol: status == .overdue ? "exclamationmark.circle.fill" : "flag.checkered",
                tint: tint(for: status)
            )
            .help(Formatters.longDate(date).capitalizedFirstLetter + " · " + Formatters.daysDistance(date))
        } else {
            TintedBadge(text: "Bez terminu", symbol: "flag", tint: Theme.slate)
        }
    }

    private func tint(for status: DeadlineStatus) -> Color {
        switch status {
        case .overdue: Theme.overdue
        case .soon: Theme.today
        case .normal, .none: Theme.upcoming
        }
    }
}

/// A date that may be empty: „Ustaw” button when empty, a compact date field with ✕ otherwise.
struct OptionalDateField: View {
    let title: String
    @Binding var date: Date?
    /// Days from today used when the user sets the date for the first time.
    var defaultOffsetDays = 0

    var body: some View {
        HStack(spacing: 4) {
            if let value = date {
                DatePicker(title, selection: Binding(get: { value }, set: { date = $0 }), displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.field)
                    .environment(\.locale, Formatters.locale)
                Button("Usuń datę", systemImage: "xmark.circle.fill") { date = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Usuń datę")
            } else {
                Button("Ustaw") {
                    let calendar = Calendar.current
                    date = calendar.adding(days: defaultOffsetDays, to: calendar.startOfDay(for: .now))
                }
                .buttonStyle(.chip)
                .help("Ustaw: \(title.lowercased())")
            }
        }
        .accessibilityLabel(title)
    }
}

/// Project checklist with a counter, toggles and a field for a new task.
struct ProjectChecklist: View {
    let client: Client
    @Environment(\.modelContext) private var context
    @State private var newTask = ""

    var body: some View {
        let tasks = client.projectTasks
        VStack(alignment: .leading, spacing: 4) {
            ForEach(tasks) { task in
                HStack(spacing: Theme.Spacing.xs) {
                    Button {
                        withAnimation(Theme.snappy) { EngagementService(context: context).toggleTask(task.id, of: client) }
                    } label: {
                        Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(task.isDone ? Theme.paid : Color.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(task.isDone ? "Oznacz jako niezrobione" : "Oznacz jako zrobione")
                    Text(task.title)
                        .font(.callout)
                        .strikethrough(task.isDone, color: .secondary)
                        .foregroundStyle(task.isDone ? .secondary : .primary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
                .contextMenu {
                    Button("Usuń zadanie", systemImage: "trash", role: .destructive) {
                        EngagementService(context: context).removeTask(task.id, from: client)
                    }
                }
            }
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: "plus.circle")
                    .foregroundStyle(.secondary)
                TextField("Dodaj zadanie", text: $newTask)
                    .textFieldStyle(.plain)
                    .font(.callout)
                    .onSubmit(add)
            }
            .padding(.top, 2)
        }
    }

    private func add() {
        withAnimation(Theme.snappy) { EngagementService(context: context).addTask(newTask, to: client) }
        newTask = ""
    }
}

extension Client {
    /// „3 / 6” for the checklist header.
    var checklistProgress: String {
        let tasks = projectTasks
        return "\(tasks.filter(\.isDone).count) / \(tasks.count)"
    }
}
