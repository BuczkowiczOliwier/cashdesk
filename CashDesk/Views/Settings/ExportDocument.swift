import SwiftUI
import UniformTypeIdentifiers

/// In-memory file for `.fileExporter` (JSON backup or CSV).
struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// What the data tab is currently exporting.
struct PendingExport {
    var document: ExportDocument
    var contentType: UTType
    var filename: String
}
