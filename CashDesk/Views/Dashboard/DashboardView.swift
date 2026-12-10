import SwiftData
import SwiftUI

struct DashboardView: View {
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    var body: some View {
        Group {
            if clients.isEmpty {
                WelcomeView()
            } else {
                DashboardContent(clients: clients)
            }
        }
        .navigationTitle("Pulpit")
    }
}

private struct DashboardContent: View {
    let clients: [Client]
    @Environment(AppState.self) private var appState

    var body: some View {
        let now = Date.now
        let metrics = MetricsService.dashboard(clients: clients, now: now)
        let sections = TaskService.sections(for: clients, now: now)

        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                GreetingHeader(dueCount: sections.dueCount)

                if metrics.overduePaymentsCount > 0 {
                    OverduePaymentsBanner(
                        count: metrics.overduePaymentsCount,
                        total: metrics.overduePaymentsTotal,
                        firstClientID: MetricsService.overduePayments(clients: clients, now: now).first?.client?.id
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                KPIGrid(metrics: metrics)

                // An adaptive grid picks one or two columns by itself. Nothing here measures the window:
                // a layout that switched on its own width changed the column's minimum size and sent
                // the split view into an endless constraint loop (lag, then a crash).
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 380), spacing: Theme.Spacing.l, alignment: .top)],
                    alignment: .leading,
                    spacing: Theme.Spacing.l
                ) {
                    TodoListCard(sections: sections, clients: clients)
                    sideColumn(now: now)
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: 1400, alignment: .leading)
            .frame(maxWidth: .infinity)
            .animation(Theme.snappy, value: metrics.overduePaymentsCount)
        }
        .background(Theme.windowBackground)
    }

    private func sideColumn(now: Date) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            RevenueChartCard(data: MetricsService.monthlyRevenue(clients: clients, months: 6, now: now))
            RecentActivityCard(activities: MetricsService.recentActivities(clients: clients, limit: 5))
        }
    }
}

private struct GreetingHeader: View {
    let dueCount: Int
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName

    var body: some View {
        let now = Date.now
        VStack(alignment: .leading, spacing: 4) {
            Text(Greeting.text(hour: Calendar.current.component(.hour, from: now), name: ownerName))
                .font(.largeTitle.weight(.bold))
            Text("\(Formatters.longDate(now).capitalizedFirstLetter) · \(Greeting.tasksLine(dueCount: dueCount))")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct KPIGrid: View {
    let metrics: DashboardMetrics

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: Theme.Spacing.m)], spacing: Theme.Spacing.m) {
            KPICard(
                title: "Zarobione w tym miesiącu",
                value: Formatters.currency(metrics.earnedThisMonth),
                symbol: "banknote",
                caption: metrics.monthOverMonthChange == nil ? "brak danych z poprz. miesiąca" : "vs. poprzedni miesiąc",
                trend: metrics.monthOverMonthChange.map { KPICard.Trend(text: Formatters.signedPercent($0), isPositive: $0 >= 0) },
                highlight: true
            )
            .help("Suma płatności oznaczonych jako opłacone w tym miesiącu")
            KPICard(
                title: "Możesz zarobić",
                value: Formatters.currency(metrics.weightedForecast),
                symbol: "sparkles",
                caption: "w lejku \(Formatters.currency(metrics.pipelineValue))"
            )
            .help("Wartość otwartych szans × prawdopodobieństwo etapu")
            KPICard(
                title: "Aktywni klienci",
                value: "\(metrics.activeClients)",
                symbol: "person.2",
                caption: "bez oddanych i przegranych"
            )
            KPICard(
                title: "Do zapłaty",
                value: Formatters.currency(metrics.unpaidTotal),
                symbol: "clock.badge.exclamationmark",
                caption: metrics.conversionRate.map { "konwersja \(Formatters.percent($0))" } ?? "konwersja –"
            )
            .help("Nieopłacone płatności. Konwersja = wygrani / (wygrani + przegrani)")
        }
    }
}

private struct OverduePaymentsBanner: View {
    let count: Int
    let total: Double
    let firstClientID: UUID?
    @Environment(AppState.self) private var appState

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(Theme.overdue)
            VStack(alignment: .leading, spacing: 2) {
                Text("Zaległe płatności: \(PolishPlural.payments(count)) na \(Formatters.currency(total))")
                    .font(.callout.weight(.semibold))
                Text("Przypomnij klientowi o wpłacie – możesz użyć szablonu „Przypomnienie o płatności”.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let firstClientID {
                Button("Pokaż klienta") { appState.openClient(firstClientID) }
                    .buttonStyle(.bordered)
            }
        }
        .padding(Theme.Spacing.s)
        .background(Theme.overdue.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.overdue.opacity(0.35), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    DashboardView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 1100, height: 900)
}
