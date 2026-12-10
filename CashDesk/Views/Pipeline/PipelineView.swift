import SwiftData
import SwiftUI

/// Kanban board of the sales pipeline.
struct PipelineView: View {
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    var body: some View {
        let metrics = MetricsService.dashboard(clients: clients)
        Group {
            if clients.isEmpty {
                PipelineEmptyState()
            } else {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: Theme.Spacing.s) {
                        ForEach(PipelineBoard.columns(for: clients)) { column in
                            PipelineColumn(column: column, allClients: clients)
                        }
                    }
                    .padding(Theme.Spacing.m)
                }
                .background(Theme.windowBackground)
            }
        }
        .navigationTitle("Lejek")
        .navigationSubtitle("w lejku \(Formatters.currency(metrics.pipelineValue)) · realnie \(Formatters.currency(metrics.weightedForecast))")
    }
}

private struct PipelineEmptyState: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        EmptyStateView(
            title: "Lejek jest pusty",
            symbol: "rectangle.split.3x1",
            message: "Dodaj pierwszą firmę – potem przeciągaj karty między etapami, aż do „Oddany”.",
            actionTitle: "Dodaj pierwszego klienta"
        ) {
            appState.showQuickAdd()
        }
    }
}

#Preview {
    PipelineView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 1400, height: 800)
}
