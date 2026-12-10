import AppKit

/// Reads whatever a map app put on the pasteboard: text and/or a link (Apple Maps also sets a URL name).
enum ClipboardService {
    static func readText(from pasteboard: NSPasteboard = .general) -> String {
        var parts: [String] = []
        if let name = pasteboard.string(forType: NSPasteboard.PasteboardType("public.url-name")), !name.trimmed.isEmpty {
            parts.append(name)
        }
        if let text = pasteboard.string(forType: .string), !text.trimmed.isEmpty {
            parts.append(text)
        }
        if let url = pasteboard.string(forType: .URL), !parts.contains(where: { $0.contains(url) }) {
            parts.append(url)
        }
        return parts.joined(separator: "\n")
    }
}
