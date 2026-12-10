import Foundation

/// Result of one phone call in the calling mode. Keys 1–4 pick it.
enum CallOutcome: String, CaseIterable, Codable, Identifiable, Sendable {
    case noAnswer
    case callBack
    case interested
    case notInterested

    var id: String { rawValue }

    var title: String {
        switch self {
        case .noAnswer: "Nie odebrał"
        case .callBack: "Oddzwonić"
        case .interested: "Zainteresowany"
        case .notInterested: "Nie zainteresowany"
        }
    }

    var symbol: String {
        switch self {
        case .noAnswer: "phone.down"
        case .callBack: "phone.arrow.up.right"
        case .interested: "hand.thumbsup.fill"
        case .notInterested: "xmark.circle"
        }
    }

    /// The digit that selects the outcome.
    var key: Character {
        switch self {
        case .noAnswer: "1"
        case .callBack: "2"
        case .interested: "3"
        case .notInterested: "4"
        }
    }

    /// Reasons offered after „Nie zainteresowany”, in the order shown.
    static let notInterestedReasons: [LostReason] = [.tooExpensive, .hasWebsite, .noNeed, .badTiming, .other]
}

extension LostReason {
    /// Label used in the calling mode (shorter, as said on the phone).
    var callTitle: String {
        switch self {
        case .badTiming: "Nie teraz"
        case .noNeed: "Nie potrzebuje"
        case .other: "Inny…"
        default: title
        }
    }
}
