import AppKit
import Foundation

/// Talking to the rest of macOS: phone, mail, browser, Finder, pasteboard.
enum SystemActions {
    /// `tel:` – handled by FaceTime / iPhone Continuity.
    static func call(_ phone: String) {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty, let url = URL(string: "tel:\(digits)") else { return }
        NSWorkspace.shared.open(url)
    }

    static func email(_ address: String, subject: String? = nil, body: String? = nil) {
        let message = ComposedMessage(recipient: address.trimmed, subject: subject ?? "", body: body ?? "")
        guard let url = message.mailtoURL else { return }
        NSWorkspace.shared.open(url)
    }

    static func open(_ message: ComposedMessage) {
        guard let url = message.mailtoURL else { return }
        NSWorkspace.shared.open(url)
    }

    /// Opens a website, adding `https://` when the user typed only the domain.
    static func openWebsite(_ address: String) {
        guard let url = websiteURL(address) else { return }
        NSWorkspace.shared.open(url)
    }

    static func websiteURL(_ address: String) -> URL? {
        let trimmed = address.trimmed
        guard !trimmed.isEmpty else { return nil }
        let withScheme = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        return URL(string: withScheme)
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
