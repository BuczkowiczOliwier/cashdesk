import Charts
import SwiftUI

/// Why deals were lost (donut).
struct LostReasonsChart: View {
    let items: [CountItem]

    var body: some View {
        let total = items.reduce(0) { $0 + $1.count }
        ChartCard(title: "Powody przegranych", symbol: "xmark.circle", subtitle: "\(total) przegranych",
                  isEmpty: items.isEmpty, emptyText: "Brak przegranych – tak trzymać!") {
            Chart(items) { item in
                SectorMark(
                    angle: .value("Liczba", item.count),
                    innerRadius: .ratio(0.62),
                    angularInset: 1.5
                )
                .cornerRadius(3)
                .foregroundStyle(by: .value("Powód", item.label))
            }
            .chartForegroundStyleScale(domain: items.map(\.label), range: Self.palette(count: items.count))
            .chartLegend(position: .trailing, alignment: .center, spacing: Theme.Spacing.m)
            .chartBackground { proxy in
                GeometryReader { geometry in
                    if let anchor = proxy.plotFrame {
                        let frame = geometry[anchor]
                        VStack(spacing: 0) {
                            Text("\(total)").font(.title2.weight(.bold)).monospacedDigit()
                            Text("razem").font(.caption).foregroundStyle(.secondary)
                        }
                        .position(x: frame.midX, y: frame.midY)
                    }
                }
            }
            .frame(height: 200)
        }
    }

    static func palette(count: Int) -> [Color] {
        let base = [PipelineStage.lost.color] + Theme.chart.reversed()
        return (0..<max(count, 1)).map { base[$0 % base.count] }
    }
}

/// Packages sold among won clients.
struct PackagesSoldChart: View {
    let items: [CountItem]

    var body: some View {
        let total = items.reduce(0) { $0 + $1.count }
        ChartCard(title: "Sprzedane pakiety", symbol: "shippingbox", subtitle: "\(total) wygranych zleceń",
                  isEmpty: items.isEmpty, emptyText: "Brak sprzedanych pakietów.") {
            Chart(Array(items.enumerated()), id: \.element.id) { index, item in
                BarMark(
                    x: .value("Liczba", item.count),
                    y: .value("Pakiet", item.label)
                )
                .foregroundStyle(Theme.chart[index % Theme.chart.count].gradient)
                .cornerRadius(4)
                .annotation(position: .trailing, spacing: 6) {
                    Text("\(item.count)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .chartYScale(domain: items.map(\.label))
            .chartXAxis(.hidden)
            .chartXScale(domain: 0...ConversionFunnelChart.paddedMax(items.map(\.count)))
            .frame(height: CGFloat(max(items.count, 3)) * 32 + 10)
        }
    }
}
