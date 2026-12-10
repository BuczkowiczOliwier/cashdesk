import SwiftData
import SwiftUI

/// „Do zrobienia”: overdue (red), today (orange), the next 7 days (grey).
struct TodoListCard: View {
    let sections: TodoSections
    let clients: [Client]

    var body: some View {
        let byID = Dictionary(clients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            SectionHeader(title: "Do zrobienia", symbol: "checklist", tint: Theme.brandText,
                          count: sections.overdue.count + sections.today.count + sections.thisWeek.count)

            if sections.isEmpty {
                ContentUnavailableView {
                    Label("Wszystko zrobione", systemImage: "checkmark.circle")
                } description: {
                    Text("Brak zaplanowanych kroków na najbliższy tydzień. Zaplanuj follow-up w karcie klienta.")
                }
                .frame(maxWidth: .infinity, minHeight: 180)
            } else {
                ForEach(TodoItem.Bucket.allCases, id: \.self) { bucket in
                    let items = sections.items(in: bucket)
                    if !items.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Circle().fill(bucket.color).frame(width: 8, height: 8)
                                Text(bucket.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(bucket.color)
                                Text("\(items.count)")
                                    .font(.caption.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.bottom, 4)
                            .accessibilityAddTraits(.isHeader)

                            ForEach(items) { item in
                                if let client = byID[item.clientID] {
                                    TodoRow(item: item, client: client)
                                        .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                                }
                            }
                        }
                    }
                }
            }
        }
        .card()
        .animation(Theme.snappy, value: sections)
    }
}

struct TodoRow: View {
    let item: TodoItem
    let client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Button {
                withAnimation(Theme.snappy) { appState.completeNextStep(of: client, context: context) }
            } label: {
                Image(systemName: isHovering ? "checkmark.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isHovering ? Theme.brandText : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .help("Zrobione – zapisz w historii i zaplanuj kolejny krok")
            .accessibilityLabel("Oznacz jako zrobione: \(item.action)")

            VStack(alignment: .leading, spacing: 2) {
                Text(item.action)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(item.company)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    StageBadge(stage: item.stage, compact: true)
                    EngagementBadge(engagement: client.engagement, compact: true)
                }
                .font(.callout)
            }
            .layoutPriority(1)

            Spacer(minLength: Theme.Spacing.xs)

            if isHovering {
                HStack(spacing: 4) {
                    Button("+1 dzień") { snooze(1) }
                        .help("Przesuń na jutro")
                    Button("+3 dni") { snooze(3) }
                        .help("Przesuń o 3 dni")
                }
                .buttonStyle(.chip)
                .transition(.opacity)
            }
            DateBadge(date: item.date)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, Theme.Spacing.xs)
        .background(isHovering ? Theme.subtleFill : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering in withAnimation(.easeOut(duration: 0.12)) { isHovering = hovering } }
        .onTapGesture { appState.openClient(client.id) }
        .contextMenu {
            Button("Zrobione", systemImage: "checkmark") { appState.completeNextStep(of: client, context: context) }
            Button("Przesuń o 1 dzień", systemImage: "arrow.right") { snooze(1) }
            Button("Przesuń o 3 dni", systemImage: "arrow.right.to.line") { snooze(3) }
            Divider()
            ClientActionsMenu(client: client)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Przesuń o 1 dzień") { snooze(1) }
        .accessibilityAction(named: "Przesuń o 3 dni") { snooze(3) }
    }

    private func snooze(_ days: Int) {
        withAnimation(Theme.snappy) { ClientService(context: context).snooze(client, days: days) }
    }
}
