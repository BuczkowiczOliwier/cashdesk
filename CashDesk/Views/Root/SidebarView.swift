import SwiftData
import SwiftUI

struct SidebarView: View {
    let clients: [Client]
    @Environment(AppState.self) private var appState
    @Query private var queriedTemplates: [MessageTemplate]
    private var templates: [MessageTemplate] { queriedTemplates.alive }

    var body: some View {
        let sections = TaskService.sections(for: clients)
        List(selection: selection) {
            Section {
                ForEach(SidebarItem.main) { item in
                    SidebarRow(item: item, badge: badge(for: item, sections: sections))
                        .tag(item)
                }
            }
            Section("Moi klienci") {
                ForEach(SidebarItem.myClients) { item in
                    EngagementDropRow(item: item, clients: clients) {
                        SidebarRow(item: item, badge: badge(for: item, sections: sections))
                    }
                    .tag(item)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            BrandLogo(variant: .horizontal, height: 24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.top, Theme.Spacing.xs)
                .padding(.bottom, Theme.Spacing.s)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            DailyGoalView(clients: clients)
                .padding(Theme.Spacing.s)
        }
    }

    private var selection: Binding<SidebarItem?> {
        Binding(
            get: { appState.selection },
            set: { newValue in
                if let newValue { appState.select(newValue) }
            }
        )
    }

    private func badge(for item: SidebarItem, sections: TodoSections) -> SidebarRow.Badge? {
        switch item {
        case .dashboard:
            if !sections.overdue.isEmpty { return .alert(sections.overdue.count) }
            return sections.today.isEmpty ? nil : .neutral(sections.today.count)
        case .pipeline:
            let open = clients.filter { $0.stage.isOpen }.count
            return open > 0 ? .neutral(open) : nil
        case .clients:
            return clients.isEmpty ? nil : .neutral(clients.count)
        case .statistics:
            return nil
        case .templates:
            return templates.isEmpty ? nil : .neutral(templates.count)
        case .realization, .care:
            let count = item.engagement.map { EngagementService.count(clients, in: $0) } ?? 0
            return count > 0 ? .neutral(count) : nil
        }
    }
}

struct SidebarRow: View {
    enum Badge: Equatable {
        case neutral(Int)
        case alert(Int)
    }

    let item: SidebarItem
    let badge: Badge?

    var body: some View {
        HStack {
            Label(item.title, systemImage: item.symbol)
                .lineLimit(1)
            Spacer(minLength: Theme.Spacing.xs)
            badgeView
                // A fixed slot: a count going from 9 to 10 must not change the row (or column) width.
                .frame(width: 34, alignment: .trailing)
        }
        .contentShape(Rectangle())
        .accessibilityHint("Skrót: ⌘\(String(item.shortcut.character))")
    }

    @ViewBuilder
    private var badgeView: some View {
        switch badge {
        case .alert(let count):
            Text("\(count)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Theme.overdue, in: Capsule())
                .help("Zaległe zadania: \(count)")
                .accessibilityLabel("Zaległe zadania: \(count)")
        case .neutral(let count):
            Text("\(count)")
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        case nil:
            Color.clear.frame(height: 1)
        }
    }
}

/// Realizacje / Opieka accept clients dragged from the list or the board.
private struct EngagementDropRow<Content: View>: View {
    let item: SidebarItem
    let clients: [Client]
    @ViewBuilder var content: Content
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var isTargeted = false

    var body: some View {
        content
            .background(
                isTargeted ? Theme.brandSoft : Color.clear,
                in: RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
            )
            .dropDestination(for: ClientTransfer.self) { items, _ in
                guard let engagement = item.engagement else { return false }
                let ids = Set(items.map(\.id))
                let dropped = clients.filter { ids.contains($0.id) && $0.engagement != engagement }
                guard !dropped.isEmpty else { return false }
                withAnimation(Theme.snappy) {
                    for client in dropped {
                        appState.requestMove(client, to: engagement, context: context)
                    }
                }
                return true
            } isTargeted: { targeted in
                if isTargeted != targeted { isTargeted = targeted }
            }
            .help("Przeciągnij tu klienta, aby przenieść go do: \(item.title)")
    }
}

/// „6 / 10 kontaktów” with a progress ring at the bottom of the sidebar.
private struct DailyGoalView: View {
    let clients: [Client]
    @AppStorage(AppSettings.Key.dailyGoal) private var dailyGoal = AppSettings.Default.dailyGoal

    var body: some View {
        let done = MetricsService.contactsToday(clients: clients)
        let goal = max(dailyGoal, 1)
        HStack(spacing: Theme.Spacing.s) {
            GoalRing(progress: Double(done) / Double(goal))
            VStack(alignment: .leading, spacing: 1) {
                Text("\(done) / \(goal) \(PolishPlural.contacts(goal))")
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                Text(done >= goal ? "Cel na dziś osiągnięty!" : "Dzisiejszy cel")
                    .font(.caption)
                    .foregroundStyle(done >= goal ? Theme.brandText : .secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Spacing.s)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                .strokeBorder(Theme.cardBorder, lineWidth: 1)
        }
        .help("Telefony, e-maile, spotkania i oferty zapisane dziś w historii klientów. Cel zmienisz w Ustawieniach.")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Dzienny cel: \(done) z \(goal) kontaktów")
    }
}

#Preview {
    SidebarView(clients: PreviewData.clients)
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 240, height: 600)
}
