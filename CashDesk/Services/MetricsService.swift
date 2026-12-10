import Foundation

struct MonthlyRevenue: Identifiable, Equatable {
    let month: Date
    let amount: Double
    var id: Date { month }
}

struct DashboardMetrics: Equatable {
    var earnedThisMonth: Double = 0
    var earnedLastMonth: Double = 0
    /// nil when last month had no revenue (no meaningful percentage).
    var monthOverMonthChange: Double?
    /// Σ value × stage probability for open stages – „Możesz zarobić”.
    var weightedForecast: Double = 0
    /// Σ value of open stages – „w lejku”.
    var pipelineValue: Double = 0
    var activeClients: Int = 0
    var unpaidTotal: Double = 0
    var overduePaymentsTotal: Double = 0
    var overduePaymentsCount: Int = 0
    /// won / (won + lost); nil when nothing is closed yet.
    var conversionRate: Double?
}

/// Money and pipeline numbers. Pure functions – easy to test and cheap enough for 500+ clients.
enum MetricsService {
    static func dashboard(clients: [Client], now: Date = .now, calendar: Calendar = .current) -> DashboardMetrics {
        var metrics = DashboardMetrics()
        let lastMonthDate = calendar.adding(months: -1, to: now)
        let today = calendar.startOfDay(for: now)

        for client in clients {
            let stage = client.stage
            if stage.isOpen {
                metrics.weightedForecast += client.weightedValue
                metrics.pipelineValue += client.value
            }
            if stage.isActive { metrics.activeClients += 1 }

            for payment in client.payments {
                if payment.isPaid, let paidAt = payment.paidAt {
                    if calendar.isDate(paidAt, inSameMonthAs: now) {
                        metrics.earnedThisMonth += payment.amount
                    } else if calendar.isDate(paidAt, inSameMonthAs: lastMonthDate) {
                        metrics.earnedLastMonth += payment.amount
                    }
                } else if !payment.isPaid {
                    metrics.unpaidTotal += payment.amount
                    if calendar.startOfDay(for: payment.dueDate) < today {
                        metrics.overduePaymentsTotal += payment.amount
                        metrics.overduePaymentsCount += 1
                    }
                }
            }
        }

        if metrics.earnedLastMonth > 0 {
            metrics.monthOverMonthChange = (metrics.earnedThisMonth - metrics.earnedLastMonth) / metrics.earnedLastMonth
        }
        metrics.conversionRate = conversionRate(clients: clients)
        return metrics
    }

    /// won / (won + lost).
    static func conversionRate(clients: [Client]) -> Double? {
        let won = clients.filter { $0.stage.isWon }.count
        let lost = clients.filter { $0.stage == .lost }.count
        guard won + lost > 0 else { return nil }
        return Double(won) / Double(won + lost)
    }

    /// Paid revenue per month, oldest first, ending with the current month.
    static func monthlyRevenue(clients: [Client], months: Int, now: Date = .now, calendar: Calendar = .current) -> [MonthlyRevenue] {
        guard months > 0 else { return [] }
        let currentMonth = calendar.startOfMonth(for: now)
        let starts = (0..<months).reversed().map { calendar.adding(months: -$0, to: currentMonth) }
        guard let firstStart = starts.first else { return [] }

        var totals: [Date: Double] = [:]
        for client in clients {
            for payment in client.payments where payment.isPaid {
                guard let paidAt = payment.paidAt, paidAt >= firstStart else { continue }
                let month = calendar.startOfMonth(for: paidAt)
                totals[month, default: 0] += payment.amount
            }
        }
        return starts.map { MonthlyRevenue(month: $0, amount: totals[$0] ?? 0) }
    }

    /// Today's real touchpoints (call, e-mail, meeting, offer) – the daily goal counter.
    static func contactsToday(clients: [Client], now: Date = .now, calendar: Calendar = .current) -> Int {
        clients.reduce(0) { count, client in
            count + client.activities.filter { $0.type.isContact && calendar.isDate($0.date, inSameDayAs: now) }.count
        }
    }

    /// Payments that are not paid and past their due date, oldest first.
    static func overduePayments(clients: [Client], now: Date = .now, calendar: Calendar = .current) -> [Payment] {
        clients
            .flatMap(\.payments)
            .filter { $0.isOverdue(now: now, calendar: calendar) }
            .sorted { $0.dueDate < $1.dueDate }
    }

    /// Latest history entries across all clients.
    static func recentActivities(clients: [Client], limit: Int = 5) -> [Activity] {
        Array(clients.flatMap(\.activities).sorted { $0.date > $1.date }.prefix(limit))
    }
}
