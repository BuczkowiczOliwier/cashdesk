import SwiftUI

/// Friendly explanation before the system permission prompt (shown once, on first launch).
struct NotificationPermissionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.Key.morningHour) private var morningHour = AppSettings.Default.morningHour
    @AppStorage(AppSettings.Key.morningMinute) private var morningMinute = AppSettings.Default.morningMinute

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            BrandLogo(variant: .mark, height: 64)
                .padding(.top, Theme.Spacing.s)

            VStack(spacing: Theme.Spacing.xs) {
                Text("Nie przegap żadnego follow-upu")
                    .font(.title2.weight(.bold))
                Text("CashDesk może przypominać Ci, do kogo dziś się odezwać.")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                benefit("sun.max.fill", "Poranne podsumowanie", "Codziennie o \(String(format: "%d:%02d", morningHour, morningMinute)): ile masz dziś zadań.")
                benefit("bell.badge.fill", "Przypomnienia przy kliencie", "W dniu terminu następnego kroku.")
                benefit("hand.raised.fill", "Bez spamu", "Tylko Twoje zadania. Godzinę zmienisz w Ustawieniach.")
            }
            .padding(Theme.Spacing.m)
            .background(Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))

            HStack {
                Button("Nie teraz") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Włącz przypomnienia") {
                    Task {
                        await NotificationService.shared.requestAuthorization()
                        dismiss()
                    }
                }
                .buttonStyle(.brand)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 440)
    }

    private func benefit(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: symbol)
                .foregroundStyle(Theme.brandText)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

#Preview {
    NotificationPermissionSheet()
}
