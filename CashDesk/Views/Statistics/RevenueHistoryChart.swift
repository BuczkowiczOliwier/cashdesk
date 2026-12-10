import Charts
import SwiftUI

/// Monthly revenue with a 6 / 12 / 24 month switch and a hover tooltip.
struct RevenueHistoryChart: View {
    let clients: [Client]
    @State private var months = 12
    @State private var rawSelection: Date?

    var body: some View {
        let data = MetricsService.monthlyRevenue(clients: clients, months: months)
        let selected = rawSelection.flatMap { date in
            data.first { Calendar.current.isDate($0.month, inSameMonthAs: date) }
        }
        let total = data.reduce(0) { $0 + $1.amount }
        let average = data.isEmpty ? 0 : total / Double(data.count)

        ChartCard(title: "Przychód miesięczny", symbol: "chart.bar.fill",
                  subtitle: "Razem \(Formatters.currency(total)) · średnio \(Formatters.currency(average)) / mies.") {
            Picker("Zakres", selection: $months) {
                Text("6 mies.").tag(6)
                Text("12 mies.").tag(12)
                Text("24 mies.").tag(24)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 230)
        } content: {
            Chart {
                ForEach(data) { month in
                    BarMark(
                        x: .value("Miesiąc", month.month, unit: .month),
                        y: .value("Przychód", month.amount)
                    )
                    .foregroundStyle(selected == nil || selected == month ? Theme.brand : Theme.brand.opacity(0.3))
                    .cornerRadius(4)
                }
                if average > 0 {
                    RuleMark(y: .value("Średnia", average))
                        .foregroundStyle(Theme.slate.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                if let selected {
                    RuleMark(x: .value("Miesiąc", selected.month, unit: .month))
                        .foregroundStyle(Color.secondary.opacity(0.12))
                        .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ChartTooltip(title: Formatters.monthLong(selected.month), value: Formatters.currency(selected.amount))
                        }
                }
            }
            .chartXSelection(value: $rawSelection)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month, count: months > 12 ? 3 : 1)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).year(.twoDigits).locale(Formatters.locale), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(Formatters.compactCurrency(amount))
                        }
                    }
                }
            }
            .frame(height: 240)
            .animation(Theme.snappy, value: months)
            .accessibilityLabel("Wykres przychodu miesięcznego")
        }
    }
}

/// Small floating label used by chart selections.
struct ChartTooltip: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Spacing.xs)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .strokeBorder(Theme.cardBorder, lineWidth: 1)
        }
    }
}
