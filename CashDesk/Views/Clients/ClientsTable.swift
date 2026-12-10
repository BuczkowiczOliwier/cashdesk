import SwiftUI

/// Native sortable table of clients.
struct ClientsTable: View {
    let clients: [Client]
    @Binding var sortOrder: [KeyPathComparator<Client>]
    @Environment(AppState.self) private var appState

    var body: some View {
        Table(of: Client.self, selection: selection, sortOrder: $sortOrder) {
            TableColumn("Firma", value: \.company) { client in
                HStack(spacing: Theme.Spacing.xs) {
                    AvatarView(name: client.company, size: 24)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) {
                            Text(client.company)
                                .fontWeight(.medium)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            EngagementBadge(engagement: client.engagement, compact: true)
                        }
                        if !client.subtitle.isEmpty {
                            Text(client.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .help(client.company)
            }
            .width(min: 200, ideal: 280)

            TableColumn("Etap", value: \.stageOrder) { client in
                StageBadge(stage: client.stage, compact: true)
            }
            .width(min: 110, ideal: 130)

            TableColumn("Źródło", value: \.sourceTitle) { client in
                Label(client.source.title, systemImage: client.source.symbol)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .width(min: 100, ideal: 120)

            TableColumn("Wartość", value: \.value) { client in
                Text(client.value > 0 ? Formatters.currency(client.value) : "—")
                    .monospacedDigit()
                    .foregroundStyle(client.value > 0 ? HierarchicalShapeStyle.primary : .tertiary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 80, ideal: 100)

            TableColumn("Następny krok", value: \.nextDateSortKey) { client in
                NextStepCell(client: client)
            }
            .width(min: 180, ideal: 240)

            TableColumn("Ostatnia zmiana", value: \.updatedAt) { client in
                Text(Formatters.relativeDay(client.updatedAt))
                    .foregroundStyle(.secondary)
                    .help(Formatters.mediumDate(client.updatedAt) + ", " + Formatters.time(client.updatedAt))
            }
            .width(min: 90, ideal: 110)
        } rows: {
            // Rows can be dragged onto Realizacje / Opieka in the sidebar (and onto the board).
            ForEach(clients) { client in
                TableRow(client)
                    .draggable(ClientTransfer(id: client.id))
            }
        }
        .contextMenu(forSelectionType: Client.ID.self) { ids in
            if let id = ids.first, let client = clients.first(where: { $0.id == id }) {
                ClientActionsMenu(client: client)
            }
        } primaryAction: { ids in
            if let id = ids.first { appState.openClient(id) }
        }
    }

    /// Selecting a row shows the client in the inspector.
    private var selection: Binding<Client.ID?> {
        Binding(
            get: { appState.selectedClientID },
            set: { id in
                appState.set(\.selectedClientID, id)
                if id != nil { appState.set(\.isInspectorPresented, true) }
            }
        )
    }
}

private struct NextStepCell: View {
    let client: Client

    var body: some View {
        if let date = client.nextDate {
            HStack(spacing: Theme.Spacing.xs) {
                Text(client.nextAction.isEmpty ? "Następny krok" : client.nextAction)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                DateBadge(date: date)
            }
        } else {
            Text("Brak zaplanowanego kroku")
                .foregroundStyle(.tertiary)
        }
    }
}
