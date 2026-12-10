import SwiftUI

/// Small celebratory card after the first win of a client. Dismisses itself after a few seconds.
struct CelebrationOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            if let celebration = appState.celebration {
                CelebrationCard(celebration: celebration) {
                    withAnimation(Theme.snappy) { appState.celebration = nil }
                }
                .padding(.top, Theme.Spacing.l)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: celebration.id) {
                    try? await Task.sleep(for: .seconds(6))
                    withAnimation(Theme.snappy) {
                        if appState.celebration?.id == celebration.id { appState.celebration = nil }
                    }
                }
            }
        }
        .animation(.spring(duration: 0.45, bounce: 0.3), value: appState.celebration)
    }
}

private struct CelebrationCard: View {
    let celebration: Celebration
    let dismiss: () -> Void
    @State private var bounce = 0

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: "party.popper.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.brand)
                .symbolEffect(.bounce, value: bounce)
                .onAppear { bounce += 1 }
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Gratulacje! Nowe zlecenie 🎉")
                    .font(.headline)
                Text("\(celebration.company) – \(Formatters.currency(celebration.value))")
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .lineLimit(2)
                if celebration.createdPayments > 0 {
                    Text("Utworzono plan płatności: zaliczka 50% (dziś) i płatność końcowa (za 3 tygodnie).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button("Zamknij", systemImage: "xmark", action: dismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Zamknij")
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: 420, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.brand.opacity(0.45), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.15), radius: 18, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}
