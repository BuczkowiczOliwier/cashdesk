import SwiftUI

/// „O aplikacji CashDesk” with the vertical logo.
struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Wersja \(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            BrandLogo(variant: .vertical, height: 110)
            Text(version)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("Osobisty CRM dla freelancera sprzedającego strony internetowe lokalnym firmom.")
                .font(.callout)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
            Text("© 2026 CashDesk")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(Theme.Spacing.xl)
        .frame(width: 360)
    }
}

#Preview {
    AboutView()
}
