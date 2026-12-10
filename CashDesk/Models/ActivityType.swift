import Foundation

enum ActivityType: String, CaseIterable, Codable, Identifiable, Sendable {
    case note
    case call
    case email
    case meeting
    case offer
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .note: "Notatka"
        case .call: "Telefon"
        case .email: "E-mail"
        case .meeting: "Spotkanie"
        case .offer: "Oferta"
        case .system: "System"
        }
    }

    var symbol: String {
        switch self {
        case .note: "note.text"
        case .call: "phone.fill"
        case .email: "envelope.fill"
        case .meeting: "person.2.fill"
        case .offer: "doc.richtext.fill"
        case .system: "gearshape.fill"
        }
    }

    /// A real touchpoint with the client – counts toward the daily goal and moves new leads forward.
    var isContact: Bool { [.call, .email, .meeting, .offer].contains(self) }

    /// Types the user can pick when adding a history entry.
    static let userSelectable: [ActivityType] = [.note, .call, .email, .meeting, .offer]

    /// Best guess of the activity type from a free-text next step ("Zadzwonić…", "Wysłać ofertę…").
    static func inferred(from text: String) -> ActivityType {
        let lowered = text.lowercased()
        if lowered.contains("ofert") { return .offer }
        if lowered.contains("zadzw") || lowered.contains("telefon") || lowered.contains("dzwoni") { return .call }
        if lowered.contains("spotka") || lowered.contains("wizyt") { return .meeting }
        if lowered.contains("mail") || lowered.contains("napisa") || lowered.contains("wiadomo") { return .email }
        return .note
    }
}
