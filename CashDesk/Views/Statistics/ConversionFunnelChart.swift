import Charts
import SwiftUI

/// How many clients reached each stage (kept true after a loss thanks to `reachedStages`).
struct ConversionFunnelChart: View {
    let steps: [FunnelStep]

    var body: some View {
        ChartCard(title: "Lejek konwersji", symbol: "line.3.horizontal.decrease",
                  subtitle: "Ilu klientów dotarło do etapu", isEmpty: steps.allSatisfy { $0.count == 0 }) {
            Chart(steps) { step in
                BarMark(
                    x: .value("Klienci", step.count),
                    y: .value("Etap", step.stage.title)
                )
                .foregroundStyle(step.stage.color.gradient)
                .cornerRadius(4)
                .annotation(position: .trailing, spacing: 6) {
                    Text("\(step.count) · \(Formatters.percent(step.rate))")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .chartYScale(domain: steps.map(\.stage.title))
            .chartXAxis(.hidden)
            .chartXScale(domain: 0...Self.paddedMax(steps.map(\.count)))
            .frame(height: 220)
        }
    }

    /// Leaves room for the trailing annotations.
    static func paddedMax(_ values: [Int]) -> Int {
        let top = max(values.max() ?? 1, 1)
        return Int((Double(top) * 1.3).rounded(.up))
    }
}
