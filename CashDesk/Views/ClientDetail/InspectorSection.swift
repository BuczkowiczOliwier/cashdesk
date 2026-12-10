import SwiftUI

/// A titled block inside the client card.
struct InspectorSection<Content: View, Accessory: View>: View {
    let title: String
    let symbol: String
    var tint: Color = .secondary
    var highlight: Color?
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.xs) {
                Label(title, systemImage: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(highlight ?? tint)
                Spacer(minLength: 0)
                accessory
            }
            .accessibilityAddTraits(.isHeader)
            content
        }
        .padding(Theme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (highlight ?? .clear).opacity(highlight == nil ? 0 : 0.07),
            in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        )
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(highlight?.opacity(0.45) ?? Theme.cardBorder, lineWidth: 1)
        }
    }
}

extension InspectorSection where Accessory == EmptyView {
    init(title: String, symbol: String, tint: Color = .secondary, highlight: Color? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, symbol: symbol, tint: tint, highlight: highlight, accessory: { EmptyView() }, content: content)
    }
}
