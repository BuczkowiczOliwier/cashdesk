import SwiftUI

/// The CashDesk logo from the brand kit (vector, light/dark variants from the asset catalog).
struct BrandLogo: View {
    enum Variant {
        /// Sign + wordmark side by side (sidebar header).
        case horizontal
        /// Sign above the wordmark (welcome screen, About).
        case vertical
        /// The „C” sign only.
        case mark
    }

    var variant: Variant = .horizontal
    var height: CGFloat = 24

    private var assetName: String {
        switch variant {
        case .horizontal: "LogoHorizontal"
        case .vertical: "LogoVertical"
        case .mark: height < 40 ? "LogoMarkSmall" : "LogoMark"
        }
    }

    var body: some View {
        Image(assetName)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel("CashDesk")
    }
}

#Preview {
    VStack(spacing: 24) {
        BrandLogo(variant: .horizontal, height: 26)
        BrandLogo(variant: .vertical, height: 120)
        BrandLogo(variant: .mark, height: 32)
    }
    .padding()
}
