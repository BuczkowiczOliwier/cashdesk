import Foundation

enum LeadSource: String, CaseIterable, Codable, Identifiable, Sendable {
    case googleMaps
    case referral
    case facebook
    case instagram
    case coldEmail
    case phone
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .googleMaps: "Google Maps"
        case .referral: "Polecenie"
        case .facebook: "Facebook"
        case .instagram: "Instagram"
        case .coldEmail: "Zimny e-mail"
        case .phone: "Telefon"
        case .other: "Inne"
        }
    }

    var symbol: String {
        switch self {
        case .googleMaps: "map"
        case .referral: "hand.thumbsup"
        case .facebook: "f.square"
        case .instagram: "camera"
        case .coldEmail: "envelope"
        case .phone: "phone"
        case .other: "ellipsis.circle"
        }
    }
}
