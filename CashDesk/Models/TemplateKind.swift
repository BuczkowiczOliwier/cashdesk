import Foundation

/// What a message template is for. Drives the automation after sending it
/// (e.g. an offer moves the client to „Oferta wysłana” and schedules a call).
enum TemplateKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case firstContact
    case followUp
    case offer
    case paymentReminder
    case review
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .firstContact: "Pierwszy kontakt"
        case .followUp: "Follow-up"
        case .offer: "Oferta"
        case .paymentReminder: "Przypomnienie o płatności"
        case .review: "Opinia i polecenie"
        case .custom: "Własny"
        }
    }

    /// Next step scheduled after the message is sent.
    var followUpAction: String {
        switch self {
        case .offer: "Zadzwonić w sprawie oferty"
        case .paymentReminder: "Sprawdzić wpłatę"
        case .review: "Sprawdzić, czy jest opinia"
        case .firstContact, .followUp, .custom: "Follow-up"
        }
    }

    var followUpDays: Int { self == .offer ? 2 : 3 }

    /// Activity type recorded in the client history.
    var activityType: ActivityType { self == .offer ? .offer : .email }
}
