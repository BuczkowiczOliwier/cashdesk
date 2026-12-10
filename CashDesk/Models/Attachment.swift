import Foundation
import SwiftData

/// A file attached to a client (offer PDF, contract, logo, photos…).
/// The bytes use external storage: SwiftData keeps large blobs as files next to the store.
@Model
final class Attachment {
    @Attribute(.unique) var id: UUID
    var fileName: String
    /// Uniform Type Identifier, e.g. "com.adobe.pdf".
    var contentType: String
    var byteCount: Int
    var addedAt: Date
    @Attribute(.externalStorage) var data: Data
    var client: Client?

    init(id: UUID = UUID(), fileName: String, contentType: String, data: Data, addedAt: Date = .now) {
        self.id = id
        self.fileName = fileName
        self.contentType = contentType
        self.byteCount = data.count
        self.addedAt = addedAt
        self.data = data
    }
}
