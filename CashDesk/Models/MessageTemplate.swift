import Foundation
import SwiftData

@Model
final class MessageTemplate {
    @Attribute(.unique) var id: UUID
    var name: String
    var body: String
    var sortOrder: Int
    /// What the template is for (`TemplateKind`). Drives the automation after sending.
    var kindRaw: String

    init(id: UUID = UUID(), name: String, body: String, sortOrder: Int, kind: TemplateKind = .custom) {
        self.id = id
        self.name = name
        self.body = body
        self.sortOrder = sortOrder
        self.kindRaw = kind.rawValue
    }
}

extension MessageTemplate {
    var kind: TemplateKind {
        get { TemplateKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }
}
