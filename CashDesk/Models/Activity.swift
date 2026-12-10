import Foundation
import SwiftData

/// A single entry in the client's contact history.
@Model
final class Activity {
    @Attribute(.unique) var id: UUID
    var typeRaw: String
    var text: String
    var date: Date
    var client: Client?

    init(id: UUID = UUID(), type: ActivityType, text: String, date: Date = .now) {
        self.id = id
        self.typeRaw = type.rawValue
        self.text = text
        self.date = date
    }
}

extension Activity {
    var type: ActivityType {
        get { ActivityType(rawValue: typeRaw) ?? .note }
        set { typeRaw = newValue.rawValue }
    }

    var isSystem: Bool { type == .system }
}
