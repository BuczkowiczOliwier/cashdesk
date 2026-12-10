import SwiftUI

/// Neutral card: system background, hairline border and a very soft shadow.
struct CardStyle: ViewModifier {
    var padding: CGFloat = Theme.Spacing.m
    var radius: CGFloat = Theme.Radius.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

extension View {
    func card(padding: CGFloat = Theme.Spacing.m, radius: CGFloat = Theme.Radius.card) -> some View {
        modifier(CardStyle(padding: padding, radius: radius))
    }
}

/// Primary call to action: mint fill with the navy label of the logo (AA in both modes).
struct BrandButtonStyle: ButtonStyle {
    var isProminent = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, 6)
            .foregroundStyle(isProminent ? Theme.onBrand : Theme.brandText)
            .background(
                isProminent ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Theme.brandSoft),
                in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == BrandButtonStyle {
    static var brand: BrandButtonStyle { BrandButtonStyle() }
    static var brandSoft: BrandButtonStyle { BrandButtonStyle(isProminent: false) }
}

/// Small rounded chip used for quick actions („+1 dzień”, „Jutro”).
struct ChipButtonStyle: ButtonStyle {
    var tint: Color = .secondary

    func makeBody(configuration: Configuration) -> some View {
        ChipBody(configuration: configuration, tint: tint)
    }

    private struct ChipBody: View {
        let configuration: ButtonStyleConfiguration
        let tint: Color
        @State private var isHovering = false

        var body: some View {
            configuration.label
                .font(.caption.weight(.medium))
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, 3)
                .foregroundStyle(tint)
                .background(
                    Color.primary.opacity(configuration.isPressed ? 0.14 : (isHovering ? 0.09 : 0.05)),
                    in: Capsule()
                )
                .contentShape(Capsule())
                .onHover { isHovering = $0 }
        }
    }
}

extension ButtonStyle where Self == ChipButtonStyle {
    static var chip: ChipButtonStyle { ChipButtonStyle() }
    static func chip(_ tint: Color) -> ChipButtonStyle { ChipButtonStyle(tint: tint) }
}
