import Foundation

/// Data for one kanban column.
struct PipelineColumnData: Identifiable {
    let stage: PipelineStage
    let clients: [Client]
    var id: PipelineStage { stage }
    var count: Int { clients.count }
    var totalValue: Double { clients.reduce(0) { $0 + $1.value } }
}

/// Payment state shown on cards of won clients.
enum PaymentProgress: Equatable {
    case noPlan
    case unpaid
    case partial(fraction: Double)
    case paid

    var title: String {
        switch self {
        case .noPlan: "Brak planu płatności"
        case .unpaid: "Czeka na wpłatę"
        case .partial(let fraction): "Wpłacono \(Formatters.percent(fraction))"
        case .paid: "Opłacone"
        }
    }
}

enum PipelineBoard {
    static func columns(for clients: [Client]) -> [PipelineColumnData] {
        let grouped = Dictionary(grouping: clients, by: \.stage)
        return PipelineStage.allCases.map { stage in
            PipelineColumnData(stage: stage, clients: sorted(grouped[stage] ?? [], in: stage))
        }
    }

    /// Open stages: by next step date (no date last); won: most recently changed; lost: most recently closed.
    static func sorted(_ clients: [Client], in stage: PipelineStage) -> [Client] {
        if stage.isOpen {
            return clients.sorted {
                switch ($0.nextDate, $1.nextDate) {
                case let (lhs?, rhs?): lhs == rhs ? $0.company < $1.company : lhs < rhs
                case (.some, .none): true
                case (.none, .some): false
                case (.none, .none): $0.updatedAt > $1.updatedAt
                }
            }
        }
        if stage == .lost {
            return clients.sorted { ($0.closedAt ?? $0.updatedAt) > ($1.closedAt ?? $1.updatedAt) }
        }
        return clients.sorted { $0.updatedAt > $1.updatedAt }
    }

    static func paymentProgress(for client: Client) -> PaymentProgress {
        let total = client.paymentsTotal
        guard total > 0 else { return .noPlan }
        let paid = client.paidAmount
        if paid <= 0 { return .unpaid }
        if paid >= total { return .paid }
        return .partial(fraction: paid / total)
    }
}
