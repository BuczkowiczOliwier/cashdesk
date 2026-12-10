import SwiftUI

/// Large number tile used on the dashboard and statistics screens.
struct KPICard: View {
    struct Trend: Equatable {
        let text: String
        let isPositive: Bool
    }

    let title: String
    let value: String
    let symbol: String
    var caption: String?
    var trend: Trend?
    var highlight = false

    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: symbol)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(highlight ? Theme.brandText : .secondary)
                    .frame(width: 26, height: 26)
                    .background(highlight ? Theme.brandSoft : Theme.subtleFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Text(value)
                .font(.system(.title, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(highlight ? Theme.brandText : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())

            HStack(spacing: Theme.Spacing.xxs) {
                if let trend {
                    Label(trend.text, systemImage: trend.isPositive ? "arrow.up.right" : "arrow.down.right")
                        .labelStyle(.titleAndIcon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(trend.isPositive ? Theme.paid : Theme.overdue)
                }
                if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(minHeight: 16, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .scaleEffect(isHovering ? 1.01 : 1)
        .animation(.snappy(duration: 0.2), value: isHovering)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    HStack {
        KPICard(title: "Zarobione w tym miesiącu", value: "12 500 zł", symbol: "banknote",
                caption: "vs. poprzedni miesiąc", trend: .init(text: "+12%", isPositive: true), highlight: true)
        KPICard(title: "Aktywni klienci", value: "14", symbol: "person.2", caption: "w tym 3 nowych")
    }
    .padding()
    .frame(width: 600)
}
