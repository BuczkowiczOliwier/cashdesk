import Charts
import SwiftUI

/// Revenue of the last 6 months; the current month is highlighted.
struct RevenueChartCard: View {
    let data: [MonthlyRevenue]

    var body: some View {
        let total = data.reduce(0) { $0 + $1.amount }
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionHeader(title: "Przychód – 6 miesięcy", symbol: "chart.bar.fill", tint: Theme.brandText)
            Text(Formatters.currency(total))
                .font(.title2.weight(.bold))
                .monospacedDigit()

            Chart(data) { month in
                BarMark(
                    x: .value("Miesiąc", month.month, unit: .month),
                    y: .value("Przychód", month.amount),
                    width: .ratio(0.6)
                )
                .foregroundStyle(month.id == data.last?.id ? Theme.brand : Theme.brand.opacity(0.35))
                .cornerRadius(4)
                .annotation(position: .top, spacing: 2) {
                    if month.amount > 0 {
                        Text(Formatters.compactCurrency(month.amount))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated).locale(Formatters.locale), centered: true)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 150)
            .accessibilityLabel("Wykres przychodu z ostatnich 6 miesięcy")
        }
        .card()
    }
}

#Preview {
    RevenueChartCard(data: MetricsService.monthlyRevenue(clients: PreviewData.clients, months: 6))
        .frame(width: 340)
        .padding()
}
