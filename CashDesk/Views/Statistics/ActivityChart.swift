import Charts
import SwiftUI

/// Contacts per day over 14 days with the daily goal line.
struct ActivityChart: View {
    let days: [DailyActivity]
    let goal: Int
    @State private var rawSelection: Date?

    var body: some View {
        let total = days.reduce(0) { $0 + $1.count }
        let reached = days.filter { $0.count >= goal }.count
        let selected = rawSelection.flatMap { date in days.first { Calendar.current.isDate($0.day, inSameDayAs: date) } }

        ChartCard(title: "Aktywność – 14 dni", symbol: "phone.arrow.up.right",
                  subtitle: "\(total) \(PolishPlural.contacts(total)) · cel osiągnięty \(reached) z 14 dni") {
            Chart {
                ForEach(days) { day in
                    BarMark(
                        x: .value("Dzień", day.day, unit: .day),
                        y: .value("Kontakty", day.count)
                    )
                    .foregroundStyle(day.count >= goal ? Theme.brand : Theme.chart[1].opacity(0.55))
                    .cornerRadius(3)
                }
                RuleMark(y: .value("Cel", goal))
                    .foregroundStyle(Theme.today)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .annotation(position: .top, alignment: .leading, spacing: 2) {
                        Text("Cel: \(goal)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.today)
                    }
                if let selected {
                    RuleMark(x: .value("Dzień", selected.day, unit: .day))
                        .foregroundStyle(Color.secondary.opacity(0.12))
                        .annotation(position: .top, spacing: 4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ChartTooltip(title: Formatters.relativeDay(selected.day), value: "\(selected.count) \(PolishPlural.contacts(selected.count))")
                        }
                }
            }
            .chartXSelection(value: $rawSelection)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 2)) { _ in
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Formatters.locale), centered: true)
                }
            }
            .chartYScale(domain: 0...(max(days.map(\.count).max() ?? 0, goal) + 2))
            .frame(height: 200)
        }
    }
}
