import Foundation

/// A step of the sales pipeline. Persisted as `rawValue` in `Client.stageRaw`.
enum PipelineStage: String, CaseIterable, Codable, Identifiable, Sendable {
    case new
    case contacted
    case offer
    case negotiation
    case inProgress
    case done
    case lost

    var id: String { rawValue }

    var title: String {
        switch self {
        case .new: "Do kontaktu"
        case .contacted: "Skontaktowano"
        case .offer: "Oferta wysłana"
        case .negotiation: "Negocjacje"
        case .inProgress: "W realizacji"
        case .done: "Oddany"
        case .lost: "Przegrany"
        }
    }

    var symbol: String {
        switch self {
        case .new: "person.crop.circle.badge.plus"
        case .contacted: "phone.connection"
        case .offer: "doc.text"
        case .negotiation: "arrow.left.arrow.right"
        case .inProgress: "hammer"
        case .done: "checkmark.seal"
        case .lost: "xmark.circle"
        }
    }

    /// Chance of closing the deal, used by the weighted forecast.
    var probability: Double {
        switch self {
        case .new: 0.10
        case .contacted: 0.20
        case .offer: 0.40
        case .negotiation: 0.65
        case .inProgress, .done: 1.0
        case .lost: 0
        }
    }

    /// Stages where the deal is still being won.
    var isOpen: Bool { [.new, .contacted, .offer, .negotiation].contains(self) }
    /// Stages that count as a won deal.
    var isWon: Bool { self == .inProgress || self == .done }
    /// Everything except finished and lost clients.
    var isActive: Bool { self != .done && self != .lost }

    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    /// The happy path used by the conversion funnel (lost is not part of it).
    static let funnel: [PipelineStage] = [.new, .contacted, .offer, .negotiation, .inProgress, .done]
}
