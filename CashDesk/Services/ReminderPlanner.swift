import Foundation

/// Which notifications should exist right now: a morning summary for the next days and a reminder
/// on the due day of each client's next step. Rebuilt from scratch on every change so it always
/// matches the data (macOS keeps at most 64 pending requests per app). Pure – unit tested.
///
/// A summary for a future morning also counts steps that are already overdue: if nothing changes
/// until then they are still waiting (and any change rebuilds the plan anyway).
enum ReminderPlanner {
    static let identifierPrefix = "pl.cashdesk."
    static let summaryDays = 7
    static let maxClientReminders = 50
    /// macOS keeps at most 64 pending requests per app.
    static let maxTotal = 64
    /// Client reminders arrive one hour after the morning summary.
    static let reminderDelayMinutes = 60

    struct Plan: Equatable {
        struct Item: Equatable {
            let identifier: String
            let title: String
            let body: String
            let fireDate: Date
        }
        var items: [Item] = []
    }

    static func plan(
        for clients: [Client],
        morning: (hour: Int, minute: Int),
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Plan {
        var plan = Plan()
        let today = calendar.startOfDay(for: now)

        for offset in 0..<summaryDays {
            let day = calendar.adding(days: offset, to: today)
            let fireDate = calendar.at(hour: morning.hour, minute: morning.minute, on: day)
            guard fireDate > now else { continue }
            let count = TaskService.dueCount(on: day, clients: clients, now: offset == 0 ? now : day, calendar: calendar)
            guard count > 0 else { continue }
            plan.items.append(.init(
                identifier: identifierPrefix + "summary." + CSVExporter.isoDay(day, calendar: calendar),
                title: "Dzień dobry! ☀️",
                body: "Masz \(PolishPlural.followUps(count)) na dziś. Powodzenia!",
                fireDate: fireDate
            ))
        }

        // „Oddzwonić” at the exact time chosen in the calling mode.
        let callbacks = clients
            .compactMap { client -> (Client, Date)? in
                guard CallQueueService.isEligible(client), let date = client.callbackAt, date > now else { return nil }
                return (client, date)
            }
            .sorted { $0.1 < $1.1 }
        for (client, fire) in callbacks {
            let phone = client.phone.trimmed
            plan.items.append(.init(
                identifier: identifierPrefix + "callback." + client.id.uuidString,
                title: "Oddzwoń: \(client.company)",
                body: "Zaplanowany telefon na \(Formatters.time(fire, timeZone: calendar.timeZone))" + (phone.isEmpty ? "." : " · \(phone)"),
                fireDate: fire
            ))
        }

        // Domain and hosting renewals of clients in Opieka, 14 days ahead (or the next morning if closer).
        for client in clients where client.engagement == .care {
            for (kind, date) in [(CareRenewal.Kind.domain, client.domainRenewal), (.hosting, client.hostingRenewal)] {
                guard let date, let fire = renewalFireDate(for: date, morning: morning, now: now, calendar: calendar) else { continue }
                let days = calendar.daysBetween(fire, date)
                plan.items.append(.init(
                    identifier: identifierPrefix + "renewal.\(kind.rawValue)." + client.id.uuidString,
                    title: "\(kind.title) do odnowienia: \(client.company)",
                    body: days > 0
                        ? "Odnowienie \(Formatters.daysDistance(date, now: fire)) – \(Formatters.mediumDate(date))."
                        : "Odnowienie dziś – \(Formatters.mediumDate(date)).",
                    fireDate: fire
                ))
            }
        }

        let remaining = max(0, min(maxClientReminders, maxTotal - plan.items.count))
        let reminders = clients
            .compactMap { client -> (Client, Date)? in
                guard client.stage != .lost, let date = client.nextDate else { return nil }
                // The exact callback reminder above replaces the morning reminder of that day.
                if let callback = client.callbackAt, calendar.isDate(callback, inSameDayAs: date) { return nil }
                let fire = calendar.at(hour: morning.hour, minute: morning.minute, on: date)
                    .addingTimeInterval(TimeInterval(reminderDelayMinutes * 60))
                return fire > now ? (client, fire) : nil
            }
            .sorted { $0.1 < $1.1 }
            .prefix(remaining)

        for (client, fire) in reminders {
            let action = client.nextAction.trimmed.isEmpty ? "Następny krok" : client.nextAction.trimmed
            plan.items.append(.init(
                identifier: identifierPrefix + "client." + client.id.uuidString,
                title: client.company,
                body: "\(action) – dziś jest termin.",
                fireDate: fire
            ))
        }
        if plan.items.count > maxTotal {
            plan.items = Array(plan.items.sorted { $0.fireDate < $1.fireDate }.prefix(maxTotal))
        }
        return plan
    }

    /// 14 days before the renewal at the morning hour; when that has passed (the renewal is closer),
    /// the next morning that is still before or on the renewal day. `nil` for past renewals.
    static func renewalFireDate(for renewal: Date, morning: (hour: Int, minute: Int), now: Date, calendar: Calendar) -> Date? {
        let renewalDay = calendar.startOfDay(for: renewal)
        guard renewalDay >= calendar.startOfDay(for: now) else { return nil }
        let planned = calendar.at(hour: morning.hour, minute: morning.minute,
                                  on: calendar.adding(days: -EngagementService.renewalReminderDays, to: renewalDay))
        if planned > now { return planned }
        let today = calendar.at(hour: morning.hour, minute: morning.minute, on: now)
        let next = today > now ? today : calendar.adding(days: 1, to: today)
        return calendar.startOfDay(for: next) <= renewalDay ? next : nil
    }
}
