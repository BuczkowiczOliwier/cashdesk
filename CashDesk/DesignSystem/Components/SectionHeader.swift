import SwiftUI

/// Title row above a card or list section.
struct SectionHeader<Trailing: View>: View {
    let title: String
    var symbol: String?
    var tint: Color = .secondary
    var count: Int?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.headline)
            if let count {
                Text("\(count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.subtleFill, in: Capsule())
            }
            Spacer(minLength: 0)
            trailing
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String, symbol: String? = nil, tint: Color = .secondary, count: Int? = nil) {
        self.init(title: title, symbol: symbol, tint: tint, count: count) { EmptyView() }
    }
}
