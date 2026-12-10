import Foundation
import SwiftData

enum BackupError: LocalizedError, Equatable {
    case unreadable
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unreadable:
            "Plik nie jest kopią zapasową CashDesk albo jest uszkodzony."
        case .unsupportedVersion(let version):
            "Ta kopia pochodzi z nowszej wersji aplikacji (format \(version))."
        }
    }
}

struct ImportSummary: Equatable {
    var clients = 0
    var activities = 0
    var payments = 0
    var attachments = 0
    /// Attachments listed in the backup without their file (automatic daily backups).
    var skippedAttachments = 0
    var templates = 0
    var packages = 0
}

/// Full JSON export / import and the automatic daily backups.
struct BackupService {
    let context: ModelContext
    var fileManager: FileManager = .default
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    static let keptBackups = 30
    static let filePrefix = "CashDesk-"

    // MARK: Encode / decode

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// `includeAttachmentData: false` keeps only the attachment list – used by the 30 daily backups,
    /// which would otherwise copy every file 30 times.
    func makeBackup(includeAttachmentData: Bool = true) -> BackupFile {
        BackupFile(
            exportedAt: now(),
            clients: context.fetchAll(Client.self)
                .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
                .map { ClientRecord($0, includeAttachmentData: includeAttachmentData) },
            templates: context.fetchAll(MessageTemplate.self)
                .sorted { $0.sortOrder < $1.sortOrder }
                .map(TemplateRecord.init),
            packages: context.fetchAll(Package.self)
                .sorted { $0.sortOrder < $1.sortOrder }
                .map(PackageRecord.init)
        )
    }

    func exportData(includeAttachmentData: Bool = true) throws -> Data {
        try Self.encoder.encode(makeBackup(includeAttachmentData: includeAttachmentData))
    }

    static func decode(_ data: Data) throws -> BackupFile {
        let file: BackupFile
        do {
            file = try decoder.decode(BackupFile.self, from: data)
        } catch {
            throw BackupError.unreadable
        }
        guard file.version <= BackupFile.currentVersion else {
            throw BackupError.unsupportedVersion(file.version)
        }
        return file
    }

    /// Replaces the whole database with the backup content.
    @discardableResult
    func importData(_ data: Data) throws -> ImportSummary {
        let file = try Self.decode(data)

        for client in context.fetchAll(Client.self) { context.delete(client) }
        for template in context.fetchAll(MessageTemplate.self) { context.delete(template) }
        for package in context.fetchAll(Package.self) { context.delete(package) }
        // Commit deletions first so unique IDs from the backup do not collide with deleted rows.
        try context.save()

        var summary = ImportSummary()
        for record in file.clients {
            let client = record.makeClient()
            context.insert(client)
            for activity in record.activities {
                context.add(activity.makeActivity(), to: client)
                summary.activities += 1
            }
            for payment in record.payments {
                context.add(payment.makePayment(), to: client)
                summary.payments += 1
            }
            for attachmentRecord in record.attachments ?? [] {
                if let attachment = attachmentRecord.makeAttachment() {
                    context.add(attachment, to: client)
                    summary.attachments += 1
                } else {
                    summary.skippedAttachments += 1
                }
            }
            summary.clients += 1
        }
        for record in file.templates {
            context.insert(record.makeTemplate())
            summary.templates += 1
        }
        for record in file.packages {
            context.insert(record.makePackage())
            summary.packages += 1
        }
        try context.save()
        return summary
    }

    // MARK: Automatic backups

    static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Backups", isDirectory: true)
    }

    func fileName(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return "\(Self.filePrefix)\(day).json"
    }

    /// Writes one backup per day (skipped when today's file exists or the database is empty)
    /// and keeps the newest `keptBackups` files. Returns the written file, if any.
    @discardableResult
    func performDailyBackupIfNeeded(in directory: URL = BackupService.defaultDirectory) throws -> URL? {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = directory.appendingPathComponent(fileName(for: now()))
        var written: URL?
        if !fileManager.fileExists(atPath: target.path) && !context.fetchAll(Client.self).isEmpty {
            try exportData(includeAttachmentData: false).write(to: target, options: .atomic)
            written = target
        }
        try pruneBackups(in: directory)
        return written
    }

    func backupFiles(in directory: URL) throws -> [URL] {
        try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(Self.filePrefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func pruneBackups(in directory: URL) throws {
        let files = try backupFiles(in: directory)
        guard files.count > Self.keptBackups else { return }
        for file in files.prefix(files.count - Self.keptBackups) {
            try fileManager.removeItem(at: file)
        }
    }
}
