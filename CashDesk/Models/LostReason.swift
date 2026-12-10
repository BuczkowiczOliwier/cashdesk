import Foundation

enum LostReason: String, CaseIterable, Codable, Identifiable, Sendable {
    case tooExpensive
    case noNeed
    case noResponse
    case competitor
    case hasWebsite
    case badTiming
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tooExpensive: "Za drogo"
        case .noNeed: "Brak potrzeby"
        case .noResponse: "Brak odpowiedzi"
        case .competitor: "Wybrał konkurencję"
        case .hasWebsite: "Ma już stronę"
        case .badTiming: "Zły moment"
        case .other: "Inne"
        }
    }

    var symbol: String {
        switch self {
        case .tooExpensive: "banknote"
        case .noNeed: "hand.raised"
        case .noResponse: "bubble.left.and.exclamationmark.bubble.right"
        case .competitor: "person.2.slash"
        case .hasWebsite: "globe"
        case .badTiming: "clock.badge.xmark"
        case .other: "questionmark.circle"
        }
    }
}
