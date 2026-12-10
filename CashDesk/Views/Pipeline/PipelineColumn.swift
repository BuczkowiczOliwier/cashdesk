import SwiftData
import SwiftUI

struct PipelineColumn: View {
    let column: PipelineColumnData
    /// All clients, for resolving dropped IDs (passed in – one query per board, not per column).
    let allClients: [Client]
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var isTargeted = false

    static let width: CGFloat = 264

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            header
            ScrollView(.vertical) {
                LazyVStack(spacing: Theme.Spacing.xs) {
                    ForEach(column.clients) { client in
                        PipelineCard(client: client)
                            .draggable(ClientTransfer(id: client.id)) {
                                PipelineCard(client: client)
                                    .frame(width: Self.width - 16)
                                    .opacity(0.9)
                            }
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                    if column.clients.isEmpty {
                        emptyPlaceholder
                    }
                }
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.bottom, Theme.Spacing.xs)
                .animation(Theme.snappy, value: column.clients.map(\.id))
            }
            .scrollIndicators(.never)

            if column.stage.isOpen {
                Button {
                    appState.showQuickAdd(stage: column.stage)
                } label: {
                    Label("Dodaj", systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.chip)
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.bottom, Theme.Spacing.xs)
                .help("Dodaj klienta do etapu „\(column.stage.title)”")
            }
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            isTargeted ? column.stage.color.opacity(0.1) : Theme.subtleFill,
            in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(isTargeted ? column.stage.color.opacity(0.6) : .clear, style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
        }
        .dropDestination(for: ClientTransfer.self) { items, _ in
            handleDrop(items)
        } isTargeted: { targeted in
            withAnimation(.easeOut(duration: 0.15)) { isTargeted = targeted }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(column.stage.title), \(PolishPlural.clients(column.count))")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Circle()
                    .fill(column.stage.color)
                    .frame(width: 9, height: 9)
                Text(column.stage.title)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(column.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.subtleFill, in: Capsule())
                Spacer(minLength: 0)
            }
            Text(Formatters.currency(column.totalValue))
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, Theme.Spacing.s)
        .padding(.top, Theme.Spacing.s)
    }

    private var emptyPlaceholder: some View {
        Text(isTargeted ? "Upuść tutaj" : "Przeciągnij kartę tutaj")
            .font(.callout)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, minHeight: 72)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
    }

    private func handleDrop(_ items: [ClientTransfer]) -> Bool {
        let ids = Set(items.map(\.id))
        let dropped = allClients.filter { ids.contains($0.id) && $0.stage != column.stage }
        guard !dropped.isEmpty else { return false }
        withAnimation(Theme.snappy) {
            for client in dropped {
                appState.requestStageChange(client, to: column.stage, context: context)
            }
        }
        return true
    }
}
