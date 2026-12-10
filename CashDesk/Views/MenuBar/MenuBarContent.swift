import AppKit
import SwiftData
import SwiftUI

/// Menu bar panel: today's follow-ups (tick them off) and quick add.
struct MenuBarContent: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Environment(\.openWindow) private var openWindow
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    var body: some View {
        let sections = TaskService.sections(for: clients)
        let items = sections.overdue + sections.today
        let byID = Dictionary(clients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.xs) {
                BrandLogo(variant: .mark, height: 22)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Na dziś").font(.headline)
                    Text(items.isEmpty ? "Wszystko zrobione ✨" : PolishPlural.tasks(items.count))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                let done = MetricsService.contactsToday(clients: clients)
                let goal = max(AppSettings.dailyGoal, 1)
                GoalRing(progress: Double(done) / Double(goal), lineWidth: 3, size: 22)
                    .help("\(done) / \(goal) \(PolishPlural.contacts(goal)) dzisiaj")
            }

            Divider()

            if items.isEmpty {
                Text("Brak zaległych i dzisiejszych zadań.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(items) { item in
                            if let client = byID[item.clientID] {
                                MenuBarTaskRow(item: item) {
                                    withAnimation(Theme.snappy) {
                                        _ = ClientService(context: context).completeNextStep(client)
                                    }
                                } open: {
                                    showMainWindow()
                                    appState.openClient(client.id)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 320)
            }

            Divider()

            HStack {
                Button("Nowy klient…", systemImage: "plus") {
                    showMainWindow()
                    appState.showQuickAdd()
                }
                Spacer()
                Button("Otwórz CashDesk") { showMainWindow() }
                Button("Zakończ", systemImage: "power") { NSApp.terminate(nil) }
                    .labelStyle(.iconOnly)
                    .help("Zakończ CashDesk")
            }
            .buttonStyle(.borderless)
        }
        .padding(Theme.Spacing.s)
        .frame(width: 340)
    }

    private func showMainWindow() {
        openWindow(id: SceneID.main)
        NSApp.activate()
    }
}

private struct MenuBarTaskRow: View {
    let item: TodoItem
    let complete: () -> Void
    let open: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Button(action: complete) {
                Image(systemName: isHovering ? "checkmark.circle" : "circle")
                    .foregroundStyle(isHovering ? Theme.brandText : Color.secondary)
            }
            .buttonStyle(.plain)
            .help("Zrobione")
            .accessibilityLabel("Oznacz jako zrobione: \(item.action)")

            VStack(alignment: .leading, spacing: 0) {
                Text(item.action).lineLimit(1)
                Text(item.company)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if item.bucket == .overdue {
                Circle().fill(Theme.overdue).frame(width: 7, height: 7)
                    .accessibilityLabel("Zaległe")
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(isHovering ? Theme.subtleFill : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture(perform: open)
    }
}
