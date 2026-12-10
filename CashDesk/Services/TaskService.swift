import Foundation

/// A follow-up shown in „Do zrobienia”.
struct TodoItem: Identifiable, Equatable {
    enum Bucket: String, CaseIterable {
        case overdue, today, thisWeek

        var title: String {
            switch self {
            case .overdue: "Zaległe"
            case .today: "Dziś"
            case .thisWeek: "Ten tydzień"
            }
        }
    }

    let clientID: UUID
    let company: String
    let action: String
    let stage: PipelineStage
    let date: Date
    let bucket: Bucket

    var id: UUID { clientID }
}

struct TodoSections: Equatable {
    var overdue: [TodoItem] = []
    var today: [TodoItem] = []
    var thisWeek: [TodoItem] = []

    var isEmpty: Bool { overdue.isEmpty && today.isEmpty && thisWeek.isEmpty }
    /// Overdue + today – shown on the Dock icon and in greetings.
    var dueCount: Int { overdue.count + today.count }

    func items(in bucket: TodoItem.Bucket) -> [TodoItem] {
        switch bucket {
        case .overdue: overdue
        case .today: today
        case .thisWeek: thisWeek
        }
    }
}

/// Groups next steps into overdue / today / the next 7 days.
enum TaskService {
    /// „Ten tydzień” is a rolling 7-day window – a calendar week would be empty on Sundays.
    static let weekWindowDays = 7

    static func sections(for clients: [Client], now: Date = .now, calendar: Calendar = .current) -> TodoSections {
        let today = calendar.startOfDay(for: now)
        var sections = TodoSections()
        for client in clients where client.stage != .lost {
            guard let date = client.nextDate else { continue }
            let days = calendar.daysBetween(today, date)
            let bucket: TodoItem.Bucket
            if days < 0 {
                bucket = .overdue
            } else if days == 0 {
                bucket = .today
            } else if days <= weekWindowDays {
                bucket = .thisWeek
            } else {
                continue
            }
            let item = TodoItem(
                clientID: client.id,
                company: client.company,
                action: client.nextAction.trimmed.isEmpty ? "Następny krok" : client.nextAction,
                stage: client.stage,
                date: date,
                bucket: bucket
            )
            switch bucket {
            case .overdue: sections.overdue.append(item)
            case .today: sections.today.append(item)
            case .thisWeek: sections.thisWeek.append(item)
            }
        }
        let byDate: (TodoItem, TodoItem) -> Bool = {
            $0.date == $1.date ? $0.company.localizedStandardCompare($1.company) == .orderedAscending : $0.date < $1.date
        }
        sections.overdue.sort(by: byDate)
        sections.today.sort(by: byDate)
        sections.thisWeek.sort(by: byDate)
        return sections
    }

    /// Number of follow-ups due on a given day (overdue ones included for today).
    static func dueCount(on day: Date, clients: [Client], now: Date = .now, calendar: Calendar = .current) -> Int {
        let target = calendar.startOfDay(for: day)
        let isToday = calendar.isDate(target, inSameDayAs: now)
        return clients.filter { client in
            guard client.stage != .lost, let date = client.nextDate else { return false }
            let start = calendar.startOfDay(for: date)
            return isToday ? start <= target : start == target
        }.count
    }

    /// Changes whenever anything that affects reminders changes – used to reschedule notifications.
    static func scheduleSignature(for clients: [Client]) -> Int {
        var hasher = Hasher()
        for client in clients.sorted(by: { $0.id.uuidString < $1.id.uuidString }) {
            hasher.combine(client.id)
            hasher.combine(client.nextDate)
            hasher.combine(client.nextAction)
            hasher.combine(client.company)
            hasher.combine(client.stageRaw)
            hasher.combine(client.engagementRaw)
            hasher.combine(client.callbackAt)
            hasher.combine(client.domainRenewal)
            hasher.combine(client.hostingRenewal)
        }
        return hasher.finalize()
    }
}
