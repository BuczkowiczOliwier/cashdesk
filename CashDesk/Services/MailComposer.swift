import AppKit

/// Sends a template message to Mail with a formatted signature.
/// `mailto:` links carry plain text only, so rich text goes through the system „compose e-mail” service.
enum MailComposer {
    static let bodyFont = NSFont.systemFont(ofSize: 13)

    /// The message body followed by the signature, ready for Mail or the pasteboard.
    /// No text colour is set on the body, so it stays readable in light and dark Mail.
    static func attributedBody(_ message: ComposedMessage, signature: NSAttributedString?) -> NSAttributedString {
        let result = NSMutableAttributedString(
            string: message.body.trimmingCharacters(in: .whitespacesAndNewlines),
            attributes: [.font: bodyFont]
        )
        if let signature, !SignatureStore.isEmpty(signature) {
            result.append(NSAttributedString(string: "\n\n", attributes: [.font: bodyFont]))
            result.append(signature)
        }
        return result
    }

    /// Opens a new e-mail in Mail. Falls back to a plain-text `mailto:` link when the service is unavailable.
    static func openInMail(_ message: ComposedMessage, signature: NSAttributedString?) {
        let body = attributedBody(message, signature: signature)
        if let service = NSSharingService(named: .composeEmail), service.canPerform(withItems: [body]) {
            service.recipients = message.recipient.isEmpty ? [] : [message.recipient]
            service.subject = message.subject
            service.perform(withItems: [body])
        } else {
            SystemActions.open(message.appendingSignature(signature?.string ?? ""))
        }
    }

    /// Copies the message as rich text (with plain text as a fallback for other apps).
    static func copy(_ message: ComposedMessage, signature: NSAttributedString?) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([attributedBody(message, signature: signature)])
    }
}
