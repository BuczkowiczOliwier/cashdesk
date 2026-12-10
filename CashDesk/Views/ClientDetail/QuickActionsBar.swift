import SwiftUI

/// One-click actions under the client header: call, e-mail, website, template, delete.
struct QuickActionsBar: View {
    let client: Client
    @Environment(AppState.self) private var appState

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            QuickActionButton(title: "Zadzwoń", symbol: "phone.fill", help: client.phone.isEmpty ? "Brak numeru telefonu" : "Zadzwoń: \(client.phone)") {
                SystemActions.call(client.phone)
            }
            .disabled(client.phone.trimmed.isEmpty)

            QuickActionButton(title: "E-mail", symbol: "envelope.fill", help: client.email.isEmpty ? "Brak adresu e-mail" : "Napisz w Mailu: \(client.email)") {
                SystemActions.email(client.email)
            }
            .disabled(client.email.trimmed.isEmpty)

            QuickActionButton(title: "Strona", symbol: "safari.fill", help: client.website.isEmpty ? "Brak adresu strony" : "Otwórz \(client.website)") {
                SystemActions.openWebsite(client.website)
            }
            .disabled(SystemActions.websiteURL(client.website) == nil)

            QuickActionButton(title: "Szablon", symbol: "text.bubble.fill", help: "Wiadomość z szablonu") {
                appState.templateMessageRequest = ClientRef(id: client.id)
            }

            QuickActionButton(title: "Usuń", symbol: "trash.fill", help: "Usuń klienta", role: .destructive) {
                appState.requestDelete(client)
            }
        }
    }
}

private struct QuickActionButton: View {
    let title: String
    let symbol: String
    let help: String
    var role: ButtonRole?
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false

    var body: some View {
        Button(role: role, action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(height: 18)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Spacing.xs)
            .background(
                isHovering && isEnabled ? Theme.brandSoft : Theme.subtleFill,
                in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(help)
        .accessibilityLabel(title)
        .accessibilityHint(help)
    }

    private var foreground: Color {
        guard isEnabled else { return Color.secondary.opacity(0.5) }
        if role == .destructive { return Theme.overdue }
        return isHovering ? Theme.brandText : .primary
    }
}
