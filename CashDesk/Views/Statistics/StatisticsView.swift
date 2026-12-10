import SwiftData
import SwiftUI

struct StatisticsView: View {
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }
    @Environment(AppState.self) private var appState

    var body: some View {
        Group {
            if clients.isEmpty {
                EmptyStateView(
                    title: "Brak statystyk",
                    symbol: "chart.bar.xaxis",
                    message: "Statystyki pojawią się, gdy dodasz klientów i zaczniesz zapisywać kontakty.",
                    actionTitle: "Dodaj pierwszego klienta"
                ) {
                    appState.showQuickAdd()
                }
            } else {
                StatisticsContent(clients: clients)
            }
        }
        .navigationTitle("Statystyki")
    }
}

private struct StatisticsContent: View {
    let clients: [Client]
    @AppStorage(AppSettings.Key.dailyGoal) private var dailyGoal = AppSettings.Default.dailyGoal

    var body: some View {
        let summary = StatisticsService.summary(clients: clients)
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                StatsKPIGrid(summary: summary)
                RevenueHistoryChart(clients: clients)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 380), spacing: Theme.Spacing.l, alignment: .top)],
                          alignment: .leading, spacing: Theme.Spacing.l) {
                    ConversionFunnelChart(steps: StatisticsService.funnel(clients: clients))
                    SourcesChart(sources: StatisticsService.sources(clients: clients))
                    ActivityChart(days: StatisticsService.dailyActivity(clients: clients), goal: max(dailyGoal, 1))
                    LostReasonsChart(items: StatisticsService.lostReasons(clients: clients))
                    PackagesSoldChart(items: StatisticsService.packagesSold(clients: clients))
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: 1400, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.windowBackground)
    }
}

private struct StatsKPIGrid: View {
    let summary: StatisticsSummary

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
            KPICard(title: "Zarobione w tym roku", value: Formatters.currency(summary.earnedThisYear), symbol: "banknote",
                    caption: "łącznie \(Formatters.currency(summary.earnedTotal))", highlight: true)
            KPICard(title: "Konwersja", value: summary.conversionRate.map(Formatters.percent) ?? "–", symbol: "target",
                    caption: "\(summary.wonCount) wygr. / \(summary.lostCount) przegr.")
                .help("Wygrani / (wygrani + przegrani)")
            KPICard(title: "Średnia wartość strony", value: summary.averageDealValue.map(Formatters.currency) ?? "–",
                    symbol: "chart.line.uptrend.xyaxis", caption: "z wygranych zleceń")
            KPICard(title: "Czas do wygranej", value: summary.averageDaysToWin.map { "\(Int($0.rounded())) \(PolishPlural.days(Int($0.rounded())))" } ?? "–",
                    symbol: "hourglass", caption: "średnio od dodania")
            KPICard(title: "Klienci", value: "\(summary.clientCount)", symbol: "person.2",
                    caption: "\(summary.newThisMonth) nowych w tym miesiącu")
        }
    }
}

#Preview {
    StatisticsView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 1200, height: 1200)
}
