import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case pipeline
    case clients
    case statistics
    case templates
    case realization
    case care

    /// Items of the upper section (unchanged since 1.0).
    static let main: [SidebarItem] = [.dashboard, .pipeline, .clients, .statistics, .templates]
    /// „Moi klienci”: Realizacje and Opieka.
    static let myClients: [SidebarItem] = [.realization, .care]

    /// The engagement a client gets when dropped on this item.
    var engagement: ClientEngagement? {
        switch self {
        case .realization: .realization
        case .care: .care
        default: nil
        }
    }

    /// The item itself is the identity, so `List(selection:)` matches rows without manual tags.
    var id: Self { self }

    var title: String {
        switch self {
        case .dashboard: "Pulpit"
        case .pipeline: "Lejek"
        case .clients: "Klienci"
        case .statistics: "Statystyki"
        case .templates: "Szablony"
        case .realization: "Realizacje"
        case .care: "Opieka"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "square.grid.2x2"
        case .pipeline: "rectangle.split.3x1"
        case .clients: "person.2"
        case .statistics: "chart.bar.xaxis"
        case .templates: "text.bubble"
        case .realization: "hammer"
        case .care: "checkmark.shield"
        }
    }

    /// ⌘1 … ⌘7
    var shortcut: KeyEquivalent {
        KeyEquivalent(Character("\((Self.allCases.firstIndex(of: self) ?? 0) + 1)"))
    }
}
