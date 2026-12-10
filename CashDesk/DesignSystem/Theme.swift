import SwiftUI

/// The only place where colours, spacing and radii are defined.
/// Colours come from Assets.xcassets (light + dark variants derived from the CashDesk logo).
enum Theme {
    // MARK: Brand
    /// Mint – fills, chart bars, goal ring, logo dot.
    static let brand = Color("BrandPrimary")
    /// Mint tuned for text (WCAG AA on light and dark backgrounds).
    static let brandText = Color("BrandPrimaryText")
    /// Ink – the navy of the logo.
    static let ink = Color("BrandSecondary")
    /// Slate – secondary brand neutral.
    static let slate = Color("BrandTertiary")
    /// 12–16 % mint for selected backgrounds and badges.
    static let brandSoft = Color("BrandSoft")
    /// Label colour on mint buttons (navy on mint, as in the logo).
    static let onBrand = Color("BrandOnPrimary")

    // MARK: Charts
    static let chart: [Color] = (1...5).map { Color("ChartPalette\($0)") }

    // MARK: Statuses
    static let overdue = Color("StatusOverdue")
    static let today = Color("StatusToday")
    static let paid = Color("StatusPaid")
    static let pastDue = Color("StatusPastDue")
    static let upcoming = Color("StatusUpcoming")

    // MARK: Surfaces
    static let cardBorder = Color("CardBorder")
    static let cardBackground = Color(nsColor: .controlBackgroundColor)
    static let windowBackground = Color(nsColor: .windowBackgroundColor)
    static let subtleFill = Color.primary.opacity(0.05)

    // MARK: Layout scale
    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }

    enum Radius {
        static let small: CGFloat = 6
        static let control: CGFloat = 8
        static let card: CGFloat = 12
        static let tile: CGFloat = 10
    }

    static let snappy = Animation.snappy(duration: 0.3)
}

// MARK: - Domain colours

extension PipelineStage {
    var color: Color {
        switch self {
        case .new: Color("StageNew")
        case .contacted: Color("StageContacted")
        case .offer: Color("StageOffer")
        case .negotiation: Color("StageNegotiation")
        case .inProgress: Color("StageInProgress")
        case .done: Color("StageDone")
        case .lost: Color("StageLost")
        }
    }
}

extension TodoItem.Bucket {
    var color: Color {
        switch self {
        case .overdue: Theme.overdue
        case .today: Theme.today
        case .thisWeek: Theme.upcoming
        }
    }
}
