import Foundation
import SwiftData

enum AttachmentError: LocalizedError, Equatable {
    case tooLarge(name: String, size: Int)
    case unreadable(name: String)

    var errorDescription: String? {
        switch self {
        case .tooLarge(let name, let size):
            "Plik „\(name)” ma \(AttachmentService.formattedSize(size)). Maksymalny rozmiar załącznika to \(AttachmentService.formattedSize(AttachmentService.maxFileSize))."
        case .unreadable(let name):
            "Nie udało się odczytać pliku „\(name)”."
        }
    }
}

/// Adding, removing and opening client attachments.
struct AttachmentService {
    let context: ModelContext
    var now: () -> Date = { .now }

    /// Large files would bloat full JSON backups (they embed the bytes), so keep a sane limit.
    static let maxFileSize = 100 * 1_024 * 1_024

    @discardableResult
    func add(data: Data, fileName: String, contentType: String, to client: Client) throws -> Attachment {
        let name = Self.sanitizedFileName(fileName)
        guard data.count <= Self.maxFileSize else { throw AttachmentError.tooLarge(name: name, size: data.count) }
        let date = now()
        let attachment = context.add(Attachment(fileName: name, contentType: contentType, data: data, addedAt: date), to: client)
        context.add(Activity(type: .system, text: "Dodano załącznik: \(name)", date: date), to: client)
        client.updatedAt = date
        return attachment
    }

    /// Reads a file picked in the open panel or dropped from Finder (sandbox security scope included).
    @discardableResult
    func addFile(at url: URL, contentType: String, to client: Client) throws -> Attachment {
        #if os(macOS)
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        #endif
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= Self.maxFileSize else { throw AttachmentError.tooLarge(name: url.lastPathComponent, size: size) }
        guard let data = try? Data(contentsOf: url) else { throw AttachmentError.unreadable(name: url.lastPathComponent) }
        return try add(data: data, fileName: url.lastPathComponent, contentType: contentType, to: client)
    }

    func delete(_ attachment: Attachment) {
        let date = now()
        if let client = attachment.client {
            context.add(Activity(type: .system, text: "Usunięto załącznik: \(attachment.fileName)", date: date), to: client)
            client.updatedAt = date
        }
        context.remove(attachment)
        try? context.save()
    }

    func rename(_ attachment: Attachment, to newName: String) {
        let name = Self.sanitizedFileName(newName)
        guard name != attachment.fileName else { return }
        attachment.fileName = name
        attachment.client?.updatedAt = now()
    }

    // MARK: Files on disk

    /// Opening or previewing needs a real file: a copy in the app's temporary folder.
    /// (Changes made in another app are not synced back – the stored attachment stays as it was.)
    static func temporaryURL(for attachment: Attachment, fileManager: FileManager = .default) throws -> URL {
        let folder = fileManager.temporaryDirectory
            .appendingPathComponent("CashDesk-Attachments", isDirectory: true)
            .appendingPathComponent(attachment.id.uuidString, isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(sanitizedFileName(attachment.fileName))
        let existingSize = (try? fileManager.attributesOfItem(atPath: url.path)[.size] as? Int) ?? nil
        if existingSize != attachment.byteCount {
            try attachment.data.write(to: url, options: .atomic)
        }
        return url
    }

    // MARK: Helpers

    /// No path separators or control characters; never empty.
    static func sanitizedFileName(_ name: String) -> String {
        let cleaned = name
            .components(separatedBy: CharacterSet(charactersIn: "/:\\").union(.controlCharacters))
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty || cleaned == "." || cleaned == ".." ? "Plik" : cleaned
    }

    /// „840 B”, „12 KB”, „3,4 MB” (Polish decimal comma).
    static func formattedSize(_ bytes: Int) -> String {
        let units = ["B", "KB", "MB", "GB"]
        var value = Double(bytes)
        var unit = 0
        while value >= 1_024 && unit < units.count - 1 {
            value /= 1_024
            unit += 1
        }
        if unit == 0 { return "\(bytes) B" }
        let rounded = value < 10 ? (value * 10).rounded() / 10 : value.rounded()
        let text = rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%.1f", rounded).replacingOccurrences(of: ".", with: ",")
        return "\(text) \(units[unit])"
    }
}
