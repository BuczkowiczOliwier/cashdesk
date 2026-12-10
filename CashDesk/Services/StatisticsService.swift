import Foundation

struct StatisticsSummary: Equatable {
    var earnedThisYear: Double = 0
    var earnedTotal: Double = 0
    var conversionRate: Double?
    var wonCount = 0
    var lostCount = 0
    var averageDealValue: Double?
    var averageDaysToWin: Double?
    var clientCount = 0
    var newThisMonth = 0
}

struct FunnelStep: Identifiable, Equatable {
    let stage: PipelineStage
    let count: Int
    /// Share of all clients that reached this stage.
    let rate: Double
    var id: PipelineStage { stage }
}

struct SourcePerformance: Identifiable, Equatable {
    let source: LeadSource
    let wonValue: Double
    let wonCount: Int
    let totalCount: Int
    var id: LeadSource { source }
}

struct DailyActivity: Identifiable, Equatable {
    let day: Date
    let count: Int
    var id: Date { day }
}

struct CountItem: Identifiable, Equatable {
    let label: String
    let count: Int
    var id: String { label }
}

/// Numbers for the Statistics screen.
enum StatisticsService {
    static func summary(clients: [Client], now: Date = .now, calendar: Calendar = .current) -> StatisticsSummary {
        var summary = StatisticsSummary()
        summary.clientCount = clients.count
        let won = clients.filter { $0.stage.isWon }
        summary.wonCount = won.count
        summary.lostCount = clients.filter { $0.stage == .lost }.count
        summary.conversionRate = MetricsService.conversionRate(clients: clients)

        let wonWithValue = won.filter { $0.value > 0 }
        if !wonWithValue.isEmpty {
            summary.averageDealValue = wonWithValue.reduce(0) { $0 + $1.value } / Double(wonWithValue.count)
        }

        let winDurations = won.compactMap { client -> Double? in
            guard let wonAt = client.wonAt else { return nil }
            return Double(max(0, calendar.daysBetween(client.createdAt, wonAt)))
        }
        if !winDurations.isEmpty {
            summary.averageDaysToWin = winDurations.reduce(0, +) / Double(winDurations.count)
        }

        summary.newThisMonth = clients.filter { calendar.isDate($0.createdAt, inSameMonthAs: now) }.count

        for payment in clients.flatMap(\.payments) where payment.isPaid {
            summary.earnedTotal += payment.amount
            if let paidAt = payment.paidAt, calendar.isDate(paidAt, equalTo: now, toGranularity: .year) {
                summary.earnedThisYear += payment.amount
            }
        }
        return summary
    }

    /// How many clients reached each stage of the happy path (based on `reachedStages`).
    static func funnel(clients: [Client]) -> [FunnelStep] {
        let total = max(clients.count, 1)
        return PipelineStage.funnel.map { stage in
            let count = clients.filter { $0.reachedStages.contains(stage) }.count
            return FunnelStep(stage: stage, count: count, rate: Double(count) / Double(total))
        }
    }

    /// Lead sources ranked by the value of won deals.
    static func sources(clients: [Client]) -> [SourcePerformance] {
        Dictionary(grouping: clients, by: \.source)
            .map { source, group in
                let won = group.filter { $0.stage.isWon }
                return SourcePerformance(
                    source: source,
                    wonValue: won.reduce(0) { $0 + $1.value },
                    wonCount: won.count,
                    totalCount: group.count
                )
            }
            .sorted {
                $0.wonValue == $1.wonValue ? $0.totalCount > $1.totalCount : $0.wonValue > $1.wonValue
            }
    }

    /// Contact activities per day for the last `days` days (oldest first, today included).
    static func dailyActivity(clients: [Client], days: Int = 14, now: Date = .now, calendar: Calendar = .current) -> [DailyActivity] {
        let today = calendar.startOfDay(for: now)
        let start = calendar.adding(days: -(days - 1), to: today)
        var counts: [Date: Int] = [:]
        for activity in clients.flatMap(\.activities) where activity.type.isContact && activity.date >= start {
            counts[calendar.startOfDay(for: activity.date), default: 0] += 1
        }
        return (0..<days).map { offset in
            let day = calendar.adding(days: offset, to: start)
            return DailyActivity(day: day, count: counts[day] ?? 0)
        }
    }

    static func lostReasons(clients: [Client]) -> [CountItem] {
        let lost = clients.filter { $0.stage == .lost }
        return LostReason.allCases
            .map { reason in CountItem(label: reason.title, count: lost.filter { ($0.lostReason ?? .other) == reason }.count) }
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
    }

    static func packagesSold(clients: [Client]) -> [CountItem] {
        let names = clients.filter { $0.stage.isWon }.map { $0.packageName ?? "Bez pakietu" }
        return Dictionary(grouping: names, by: { $0 })
            .map { CountItem(label: $0.key, count: $0.value.count) }
            .sorted { $0.count == $1.count ? $0.label < $1.label : $0.count > $1.count }
    }
}
