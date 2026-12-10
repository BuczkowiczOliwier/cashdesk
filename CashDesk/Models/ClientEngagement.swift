import Foundation

/// Where the cooperation with a client stands – separate from the sales pipeline stage.
/// Persisted as `Client.engagementRaw`; `nil` means `.prospect`, so every client saved before
/// this field existed is a prospect after the (lightweight) migration.
enum ClientEngagement: String, CaseIterable, Codable, Identifiable, Sendable {
    /// Potential client – being found, called and offered a website.
    case prospect
    /// The website is being built right now.
    case realization
    /// The website is published and looked after for a monthly fee.
    case care

    var id: String { rawValue }

    var title: String {
        switch self {
        case .prospect: "Potencjalny"
        case .realization: "Realizacja"
        case .care: "Opieka"
        }
    }

    /// Text of the capsule shown next to the client on every list.
    var badgeTitle: String {
        switch self {
        case .prospect: "POTENCJALNY"
        case .realization: "REALIZACJA"
        case .care: "OPIEKA"
        }
    }

    var symbol: String {
        switch self {
        case .prospect: "person.crop.circle"
        case .realization: "hammer"
        case .care: "checkmark.shield"
        }
    }
}

/// Work phase of a website being built (Realizacje).
enum ProjectPhase: String, CaseIterable, Codable, Identifiable, Sendable {
    case brief
    case design
    case approval
    case deployment
    case published

    var id: String { rawValue }

    var title: String {
        switch self {
        case .brief: "Brief / materiały"
        case .design: "Projekt"
        case .approval: "Akceptacja klienta"
        case .deployment: "Wdrożenie"
        case .published: "Opublikowana"
        }
    }

    var symbol: String {
        switch self {
        case .brief: "tray.and.arrow.down"
        case .design: "paintbrush.pointed"
        case .approval: "hand.thumbsup"
        case .deployment: "server.rack"
        case .published: "globe"
        }
    }

    var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }

    /// 0…1 for the progress bar (the first phase already shows a sliver of progress).
    var progress: Double { Double(order + 1) / Double(Self.allCases.count) }

    var next: ProjectPhase? {
        let all = Self.allCases
        return order + 1 < all.count ? all[order + 1] : nil
    }
}

/// Payment state of a project, derived from the client's payment plan (no separate storage).
enum ProjectPaymentStatus: String, CaseIterable, Identifiable, Sendable {
    case waiting
    case deposit
    case paidInFull

    var id: String { rawValue }

    var title: String {
        switch self {
        case .waiting: "Czeka"
        case .deposit: "Zaliczka"
        case .paidInFull: "Zapłacone w całości"
        }
    }

    var symbol: String {
        switch self {
        case .waiting: "hourglass"
        case .deposit: "banknote"
        case .paidInFull: "checkmark.circle.fill"
        }
    }
}

/// One item of a project checklist. Stored as JSON in `Client.projectTasksJSON`.
struct ProjectTask: Codable, Equatable, Identifiable, Sendable {
    var id: UUID = UUID()
    var title: String
    var isDone: Bool = false
}
