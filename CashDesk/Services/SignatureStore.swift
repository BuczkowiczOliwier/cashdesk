import AppKit

/// The user's e-mail signature (rich text with links and images), stored as flat RTFD
/// in Application Support so formatting and a pasted logo survive.
enum SignatureStore {
    static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("EmailSignature.rtfd-data")
    }

    static func load() -> NSAttributedString? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return NSAttributedString(rtfd: data, documentAttributes: nil)
    }

    /// Saves the signature; an empty one removes the file.
    static func save(_ signature: NSAttributedString) {
        if isEmpty(signature) {
            try? FileManager.default.removeItem(at: fileURL)
            return
        }
        let range = NSRange(location: 0, length: signature.length)
        guard let data = signature.rtfd(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd]) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }

    /// No text and no pictures.
    static func isEmpty(_ signature: NSAttributedString?) -> Bool {
        guard let signature else { return true }
        return signature.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Converts HTML code from a signature generator into rich text (must run on the main thread).
    static func attributedString(fromHTML html: String) -> NSAttributedString? {
        let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let document = trimmed.lowercased().contains("<html") ? trimmed : "<html><head><meta charset=\"utf-8\"></head><body>\(trimmed)</body></html>"
        return try? NSAttributedString(
            data: Data(document.utf8),
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue
            ],
            documentAttributes: nil
        )
    }
}
