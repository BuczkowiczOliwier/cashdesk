import SwiftUI

/// Discreet capsule at the bottom of the main window. Dismisses itself after 3 seconds.
struct ToastOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            if let toast = appState.toast {
                Label(toast.text, systemImage: toast.symbol)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.vertical, Theme.Spacing.xs)
                    .background(.regularMaterial, in: Capsule())
                    .overlay { Capsule().strokeBorder(Theme.cardBorder, lineWidth: 1) }
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    .padding(.bottom, Theme.Spacing.l)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast.id) {
                        try? await Task.sleep(for: .seconds(3))
                        withAnimation(Theme.snappy) {
                            if appState.toast?.id == toast.id { appState.toast = nil }
                        }
                    }
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .animation(Theme.snappy, value: appState.toast)
        .allowsHitTesting(false)
    }
}
