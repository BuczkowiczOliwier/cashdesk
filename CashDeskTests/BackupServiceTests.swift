import XCTest
import SwiftData
@testable import CashDesk

final class BackupServiceTests: XCTestCase {
    private func backupService(_ store: TestStore, now: Date = TestDates.now) -> BackupService {
        BackupService(context: store.context, calendar: TestDates.calendar, now: { now })
    }

    private func makePopulatedStore() -> TestStore {
        let store = TestStore()
        DefaultContent.seedIfNeeded(in: store.context)
        SampleDataService(context: store.context, calendar: TestDates.calendar, now: TestDates.now).load()
        return store
    }

    func testExportImportRoundTripPreservesEverything() throws {
        let source = makePopulatedStore()
        let data = try backupService(source).exportData()
        let original = backupService(source).makeBackup()

        let target = TestStore()
        target.makeClient("Do usunięcia")
        let summary = try backupService(target).importData(data)

        XCTAssertEqual(summary.clients, original.clients.count)
        XCTAssertEqual(summary.templates, 5)
        XCTAssertEqual(summary.packages, 3)
        let reimported = backupService(target).makeBackup()
        XCTAssertEqual(reimported.clients, original.clients)
        XCTAssertEqual(reimported.templates, original.templates)
        XCTAssertEqual(reimported.packages, original.packages)
        XCTAssertFalse(target.context.fetchAll(Client.self).contains { $0.company == "Do usunięcia" })
    }

    func testInvalidDataIsRejectedWithoutTouchingStore() {
        let store = TestStore()
        store.makeClient("Zostaje")
        XCTAssertThrowsError(try backupService(store).importData(Data("nie json".utf8))) { error in
            XCTAssertEqual(error as? BackupError, .unreadable)
        }
        XCTAssertEqual(store.context.fetchAll(Client.self).count, 1)
    }

    func testNewerVersionIsRejected() throws {
        var file = BackupFile(exportedAt: TestDates.now, clients: [], templates: [], packages: [])
        file.version = BackupFile.currentVersion + 1
        let data = try BackupService.encoder.encode(file)
        XCTAssertThrowsError(try BackupService.decode(data)) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedVersion(BackupFile.currentVersion + 1))
        }
    }

    func testDailyBackupIsWrittenOncePerDayAndPruned() throws {
        let store = TestStore()
        store.makeClient()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for day in 1...35 {
            let name = String(format: "CashDesk-2026-09-%02d.json", min(day, 30)) + (day > 30 ? ".old" : "")
            try Data("{}".utf8).write(to: directory.appendingPathComponent(day > 30 ? "CashDesk-2026-08-\(day - 30).json" : name))
        }

        let service = backupService(store)
        let written = try service.performDailyBackupIfNeeded(in: directory)
        XCTAssertEqual(written?.lastPathComponent, "CashDesk-2026-11-15.json")
        XCTAssertNil(try service.performDailyBackupIfNeeded(in: directory))

        let files = try service.backupFiles(in: directory)
        XCTAssertEqual(files.count, BackupService.keptBackups)
        XCTAssertEqual(files.last?.lastPathComponent, "CashDesk-2026-11-15.json")
        XCTAssertFalse(files.contains { $0.lastPathComponent.hasPrefix("CashDesk-2026-08") })
    }

    func testEmptyDatabaseIsNotBackedUp() throws {
        let store = TestStore()
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        XCTAssertNil(try backupService(store).performDailyBackupIfNeeded(in: directory))
    }
}
