import XCTest
import SwiftData
@testable import CashDesk

final class AttachmentServiceTests: XCTestCase {
    private func service(_ store: TestStore) -> AttachmentService {
        AttachmentService(context: store.context, now: { TestDates.now })
    }

    func testAddingAttachmentStoresDataAndWritesHistory() throws {
        let store = TestStore()
        let client = store.makeClient()
        let attachment = try service(store).add(data: Data("PDF".utf8), fileName: "oferta.pdf", contentType: "com.adobe.pdf", to: client)

        XCTAssertEqual(client.attachments.map(\.fileName), ["oferta.pdf"])
        XCTAssertEqual(attachment.byteCount, 3)
        XCTAssertEqual(attachment.client?.id, client.id)
        XCTAssertTrue(client.activities.contains { $0.isSystem && $0.text == "Dodano załącznik: oferta.pdf" })
        XCTAssertTrue(ClientQuery.matches(client, search: "oferta"), "file names are searchable")
    }

    func testDeleteRemovesAttachmentAndLogsIt() throws {
        let store = TestStore()
        let client = store.makeClient()
        let attachment = try service(store).add(data: Data([1]), fileName: "umowa.docx", contentType: "public.data", to: client)
        service(store).delete(attachment)
        XCTAssertTrue(client.attachments.isEmpty)
        XCTAssertTrue(client.activities.contains { $0.text == "Usunięto załącznik: umowa.docx" })
    }

    func testTooLargeFileIsRejected() {
        let store = TestStore()
        let client = store.makeClient()
        let data = Data(count: AttachmentService.maxFileSize + 1)
        XCTAssertThrowsError(try service(store).add(data: data, fileName: "film.mov", contentType: "public.movie", to: client)) { error in
            XCTAssertEqual(error as? AttachmentError, .tooLarge(name: "film.mov", size: data.count))
        }
        XCTAssertTrue(client.attachments.isEmpty)
    }

    func testFileNameSanitizingAndSizes() {
        XCTAssertEqual(AttachmentService.sanitizedFileName("../a/b:c.pdf"), "..-a-b-c.pdf")
        XCTAssertEqual(AttachmentService.sanitizedFileName("  "), "Plik")
        XCTAssertEqual(AttachmentService.formattedSize(840), "840 B")
        XCTAssertEqual(AttachmentService.formattedSize(12 * 1_024), "12 KB")
        XCTAssertEqual(AttachmentService.formattedSize(Int(3.4 * 1_024 * 1_024)), "3,4 MB")
    }

    func testTemporaryCopyHasTheContent() throws {
        let store = TestStore()
        let client = store.makeClient()
        let attachment = try service(store).add(data: Data("treść".utf8), fileName: "notatka.txt", contentType: "public.plain-text", to: client)
        let url = try AttachmentService.temporaryURL(for: attachment)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        XCTAssertEqual(url.lastPathComponent, "notatka.txt")
        XCTAssertEqual(try Data(contentsOf: url), Data("treść".utf8))
    }

    func testBackupRoundTripKeepsFilesButDailyBackupOnlyListsThem() throws {
        let source = TestStore()
        let client = source.makeClient()
        try service(source).add(data: Data("logo".utf8), fileName: "logo.png", contentType: "public.png", to: client)
        let backup = BackupService(context: source.context, calendar: TestDates.calendar, now: { TestDates.now })

        let full = TestStore()
        let fullSummary = try BackupService(context: full.context).importData(try backup.exportData())
        XCTAssertEqual(fullSummary.attachments, 1)
        XCTAssertEqual(full.context.fetchAll(Client.self).first?.attachments.first?.data, Data("logo".utf8))

        let light = TestStore()
        let lightSummary = try BackupService(context: light.context).importData(try backup.exportData(includeAttachmentData: false))
        XCTAssertEqual(lightSummary.attachments, 0)
        XCTAssertEqual(lightSummary.skippedAttachments, 1)
    }

    func testOldBackupWithoutAttachmentsStillImports() throws {
        let json = """
        {"version":1,"exportedAt":"2026-11-15T11:00:00Z","templates":[],"packages":[],
         "clients":[{"id":"\(UUID().uuidString)","company":"Stara kopia","person":"","phone":"","email":"","website":"",
         "city":"","industry":"","source":"other","stage":"new","value":0,"notes":"","nextAction":"",
         "createdAt":"2026-01-01T10:00:00Z","updatedAt":"2026-01-01T10:00:00Z","reachedStages":["new"],
         "activities":[],"payments":[]}]}
        """
        let store = TestStore()
        let summary = try BackupService(context: store.context).importData(Data(json.utf8))
        XCTAssertEqual(summary.clients, 1)
        XCTAssertTrue(store.context.fetchAll(Client.self).first?.attachments.isEmpty ?? false)
    }
}
