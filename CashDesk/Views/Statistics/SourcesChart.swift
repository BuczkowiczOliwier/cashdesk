import Charts
import SwiftUI

/// Lead sources ranked by the value of won deals.
struct SourcesChart: View {
    let sources: [SourcePerformance]

    var body: some View {
        let maxValue = max(sources.map(\.wonValue).max() ?? 0, 1)
        ChartCard(title: "Najlepsze źródła", symbol: "star", subtitle: "Wartość wygranych · wygrani / wszyscy",
                  isEmpty: sources.isEmpty) {
            Chart(sources) { source in
                BarMark(
                    x: .value("Wartość wygranych", source.wonValue),
                    y: .value("Źródło", source.source.title)
                )
                .foregroundStyle(Theme.chart[0].gradient)
                .cornerRadius(4)
                .annotation(position: .trailing, spacing: 6) {
                    Text("\(Formatters.compactCurrency(source.wonValue)) · \(source.wonCount)/\(source.totalCount)")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .chartYScale(domain: sources.map(\.source.title))
            .chartXAxis(.hidden)
            .chartXScale(domain: 0...maxValue * 1.45)
            .frame(height: CGFloat(max(sources.count, 3)) * 30 + 10)
        }
    }
}
