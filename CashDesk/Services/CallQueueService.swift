import Foundation

/// One company in today's calling queue and why it is there.
struct CallQueueEntry: Identifiable, Equatable {
    enum Reason: Equatable {
        /// „Oddzwonić” planned for today (or already overdue) at this time.
        case callback(Date)
        /// The next contact date is today or has passed (e.g. after „Nie odebrał”).
        case followUp(Date)
        /// A new lead „Do kontaktu” nobody has talked to yet.
        case new
    }

    let clientID: UUID
    let reason: Reason

    var id: UUID { clientID }
}

/// Builds today's calling queue. Pure – unit tested.
///
/// Only potential clients take part: not „Przegrany”, not won, not in Realizacje or Opieka.
/// Order: callbacks due today by time, then due follow-ups by date, then brand-new leads.
enum CallQueueService {
    static func isEligible(_ client: Client) -> Bool {
        client.engagement == .prospect && client.stage.isOpen
    }

    static func queue(for clients: [Client], now: Date = .now, calendar: Calendar = .current) -> [CallQueueEntry] {
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.adding(days: 1, to: today)

        var callbacks: [(Client, Date)] = []
        var followUps: [(Client, Date)] = []
        var fresh: [Client] = []

        for client in clients where isEligible(client) {
            if let callback = client.callbackAt {
                // A callback planned for a later day keeps the client out of today's list.
                if callback < tomorrow { callbacks.append((client, callback)) }
                continue
            }
            if let next = client.nextDate {
                if calendar.startOfDay(for: next) <= today { followUps.append((client, next)) }
                continue
            }
            if client.stage == .new && !client.activities.contains(where: { $0.type.isContact }) {
                fresh.append(client)
            }
        }

        callbacks.sort { $0.1 == $1.1 ? byCompany($0.0, $1.0) : $0.1 < $1.1 }
        followUps.sort { lhs, rhs in
            let left = calendar.startOfDay(for: lhs.1), right = calendar.startOfDay(for: rhs.1)
            return left == right ? byCompany(lhs.0, rhs.0) : left < right
        }
        fresh.sort { $0.createdAt == $1.createdAt ? byCompany($0, $1) : $0.createdAt < $1.createdAt }

        return callbacks.map { CallQueueEntry(clientID: $0.0.id, reason: .callback($0.1)) }
            + followUps.map { CallQueueEntry(clientID: $0.0.id, reason: .followUp($0.1)) }
            + fresh.map { CallQueueEntry(clientID: $0.id, reason: .new) }
    }

    /// Short label shown in the queue list („Oddzwonić 16:00”, „Zaległe od wtorku”, „Nowy”).
    static func label(for reason: CallQueueEntry.Reason, now: Date = .now, calendar: Calendar = .current) -> String {
        switch reason {
        case .callback(let date):
            if calendar.isDate(date, inSameDayAs: now) {
                return date <= now ? "Oddzwonić – już \(Formatters.time(date))" : "Oddzwonić \(Formatters.time(date))"
            }
            return "Oddzwonić – zaległe (\(Formatters.relativeDay(date, now: now).lowercased()))"
        case .followUp(let date):
            return calendar.isDate(date, inSameDayAs: now)
                ? "Kontakt na dziś"
                : "Zaległe od: \(Formatters.relativeDay(date, now: now).lowercased())"
        case .new:
            return "Nowy – pierwszy kontakt"
        }
    }

    private static func byCompany(_ lhs: Client, _ rhs: Client) -> Bool {
        lhs.company.localizedStandardCompare(rhs.company) == .orderedAscending
    }
}

/// The state of one calling session: who is next, what happened, undo. Pure value type – unit tested.
struct CallSession: Equatable {
    struct Result: Equatable {
        let clientID: UUID
        let outcome: CallOutcome
        let undo: CallUndoToken
    }

    struct Summary: Equatable {
        var calls = 0
        var noAnswer = 0
        var callBack = 0
        var interested = 0
        var notInterested = 0
    }

    /// Clients still to call; the first one is on screen.
    private(set) var pending: [UUID]
    private(set) var results: [Result] = []

    init(queue: [UUID]) {
        // A client must not be called twice in one session even if the input repeats.
        var seen = Set<UUID>()
        pending = queue.filter { seen.insert($0).inserted }
    }

    var current: UUID? { pending.first }
    var isFinished: Bool { pending.isEmpty }
    var total: Int { results.count + pending.count }
    /// 1-based number of the company on screen („3 / 12”); equals `total` when finished.
    var position: Int { min(results.count + 1, total) }
    var progress: Double { total == 0 ? 0 : Double(results.count) / Double(total) }

    /// Records the outcome for the company on screen and moves on.
    mutating func record(_ outcome: CallOutcome, undo: CallUndoToken) {
        guard let id = pending.first, id == undo.clientID else { return }
        pending.removeFirst()
        results.append(Result(clientID: id, outcome: outcome, undo: undo))
    }

    /// „Pomiń” – the company goes to the end of the queue.
    mutating func skip() {
        guard pending.count > 1 else { return }
        pending.append(pending.removeFirst())
    }

    /// Drops a client that no longer exists (deleted during the session).
    mutating func remove(_ id: UUID) {
        pending.removeAll { $0 == id }
    }

    /// Takes back the last outcome and puts that company on screen again.
    @discardableResult
    mutating func undoLast() -> Result? {
        guard let last = results.popLast() else { return nil }
        pending.insert(last.clientID, at: 0)
        return last
    }

    var summary: Summary {
        var summary = Summary(calls: results.count)
        for result in results {
            switch result.outcome {
            case .noAnswer: summary.noAnswer += 1
            case .callBack: summary.callBack += 1
            case .interested: summary.interested += 1
            case .notInterested: summary.notInterested += 1
            }
        }
        return summary
    }
}
