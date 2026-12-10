import Foundation
import SwiftData

/// Everything a call outcome may change on a client – restored by „Cofnij”.
struct ClientCallSnapshot: Equatable {
    var stageRaw: String
    var reachedStagesRaw: [String]
    var closedAt: Date?
    var wonAt: Date?
    var lostReasonRaw: String?
    var lostReasonNote: String?
    var nextAction: String
    var nextDate: Date?
    var callAttemptsRaw: Int?
    var callbackAt: Date?
    var lastCallAt: Date?
    var updatedAt: Date

    init(_ client: Client) {
        stageRaw = client.stageRaw
        reachedStagesRaw = client.reachedStagesRaw
        closedAt = client.closedAt
        wonAt = client.wonAt
        lostReasonRaw = client.lostReasonRaw
        lostReasonNote = client.lostReasonNote
        nextAction = client.nextAction
        nextDate = client.nextDate
        callAttemptsRaw = client.callAttemptsRaw
        callbackAt = client.callbackAt
        lastCallAt = client.lastCallAt
        updatedAt = client.updatedAt
    }

    func restore(on client: Client) {
        client.stageRaw = stageRaw
        client.reachedStagesRaw = reachedStagesRaw
        client.closedAt = closedAt
        client.wonAt = wonAt
        client.lostReasonRaw = lostReasonRaw
        client.lostReasonNote = lostReasonNote
        client.nextAction = nextAction
        client.nextDate = nextDate
        client.callAttemptsRaw = callAttemptsRaw
        client.callbackAt = callbackAt
        client.lastCallAt = lastCallAt
        client.updatedAt = updatedAt
    }
}

/// What „Cofnij” needs: the client as it was and the history entries the outcome added.
struct CallUndoToken: Equatable {
    let clientID: UUID
    let snapshot: ClientCallSnapshot
    let createdActivityIDs: Set<UUID>
}

/// Applies the result of a phone call to a client: history entry („Telefon”), next contact,
/// callback time, stage and lost reason. Every method returns a token that undoes it.
struct CallOutcomeService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    init(context: ModelContext, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.calendar = calendar
        self.now = now
    }

    private var clients: ClientService {
        ClientService(context: context, calendar: calendar, now: now)
    }

    // MARK: Outcomes

    /// „Nie odebrał”: next attempt on the next working day, attempt counter +1.
    @discardableResult
    func noAnswer(_ client: Client, note: String = "") -> CallUndoToken {
        record(client) {
            let date = now()
            let attempt = client.callAttempts + 1
            let next = Self.nextWorkingDay(after: date, calendar: calendar)
            client.callAttempts = attempt
            client.callbackAt = nil
            client.lastCallAt = date
            client.nextAction = "Zadzwonić ponownie (próba \(attempt + 1))"
            client.nextDate = next
            // Not a conversation: the lead stays „Do kontaktu”, so no automatic stage change here.
            let text = entry("Nie odebrał", details: ["próba \(attempt)", "kolejna próba: \(Formatters.longDate(next))"], note: note)
            context.add(Activity(type: .call, text: text, date: date), to: client)
            clients.touch(client)
        }
    }

    /// „Oddzwonić”: exact callback time (also the next contact day) and an optional note.
    @discardableResult
    func callBack(_ client: Client, at callbackDate: Date, note: String = "") -> CallUndoToken {
        record(client) {
            let date = now()
            let trimmedNote = note.trimmed
            client.callAttempts = 0
            client.lastCallAt = date
            client.callbackAt = callbackDate
            client.nextDate = calendar.startOfDay(for: callbackDate)
            client.nextAction = "Oddzwonić o \(Formatters.time(callbackDate, timeZone: calendar.timeZone))" + (trimmedNote.isEmpty ? "" : " – \(trimmedNote)")
            let when = "\(Formatters.relativeDay(callbackDate, now: date, calendar: calendar).lowercased()), \(Formatters.time(callbackDate, timeZone: calendar.timeZone))"
            let text = entry("Oddzwonić", details: ["termin: \(when)"], note: trimmedNote)
            clients.addActivity(to: client, type: .call, text: text, date: date)
        }
    }

    /// „Zainteresowany”: the offer goes out – stage „Oferta wysłana” and a call about it in 2 days.
    @discardableResult
    func interested(_ client: Client, offerName: String, note: String = "") -> CallUndoToken {
        record(client) {
            let date = now()
            client.callAttempts = 0
            client.lastCallAt = date
            client.callbackAt = nil
            clients.addActivity(to: client, type: .call, text: entry("Zainteresowany", details: ["wysyłam ofertę"], note: note), date: date)
            if client.stage.isOpen, client.stage.order < PipelineStage.offer.order {
                clients.changeStage(client, to: .offer)
            }
            let name = offerName.trimmed.isEmpty ? "Oferta" : offerName.trimmed
            context.add(Activity(type: .offer, text: "Wysłano ofertę: \(name)", date: date), to: client)
            let followUp = calendar.adding(days: TemplateKind.offer.followUpDays, to: calendar.startOfDay(for: date))
            clients.setNextStep(client, action: TemplateKind.offer.followUpAction, date: followUp)
        }
    }

    /// „Nie zainteresowany”: stage „Przegrany” with the reason (and its text for „Inny…”).
    @discardableResult
    func notInterested(_ client: Client, reason: LostReason, detail: String = "", note: String = "") -> CallUndoToken {
        record(client) {
            let date = now()
            let trimmedDetail = detail.trimmed
            client.callAttempts = 0
            client.lastCallAt = date
            client.callbackAt = nil
            client.nextAction = ""
            client.nextDate = nil
            let reasonText = reason == .other && !trimmedDetail.isEmpty ? trimmedDetail : reason.callTitle
            clients.addActivity(to: client, type: .call, text: entry("Nie zainteresowany", details: ["powód: \(reasonText)"], note: note), date: date)
            clients.changeStage(client, to: .lost, lostReason: reason)
            client.lostReasonNote = trimmedDetail.isEmpty ? nil : trimmedDetail
        }
    }

    // MARK: Undo

    /// Restores the client and removes the history entries added by the outcome.
    func undo(_ token: CallUndoToken, on client: Client) {
        guard client.id == token.clientID else { return }
        let added = client.activities.filter { token.createdActivityIDs.contains($0.id) }
        for activity in added {
            context.remove(activity)
        }
        token.snapshot.restore(on: client)
        try? context.save()
    }

    // MARK: Helpers

    /// The next Monday–Friday after `date` (Friday, Saturday and Sunday → Monday).
    static func nextWorkingDay(after date: Date, calendar: Calendar) -> Date {
        var day = calendar.adding(days: 1, to: calendar.startOfDay(for: date))
        while calendar.isDateInWeekend(day) {
            day = calendar.adding(days: 1, to: day)
        }
        return day
    }

    private func record(_ client: Client, change: () -> Void) -> CallUndoToken {
        let snapshot = ClientCallSnapshot(client)
        let before = Set(client.activities.map(\.id))
        change()
        let created = Set(client.activities.map(\.id)).subtracting(before)
        return CallUndoToken(clientID: client.id, snapshot: snapshot, createdActivityIDs: created)
    }

    /// „Wynik: Nie odebrał · próba 2 · kolejna próba: …” plus the call note on a new line.
    private func entry(_ result: String, details: [String], note: String) -> String {
        let head = (["Wynik: \(result)"] + details).joined(separator: " · ")
        let trimmed = note.trimmed
        return trimmed.isEmpty ? head : head + "\n" + trimmed
    }
}

/// Quick callback times offered in the „Oddzwonić” popover.
enum CallbackPreset: String, CaseIterable, Identifiable {
    case inAnHour
    case today16
    case tomorrow10
    case monday10

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inAnHour: "Za godzinę"
        case .today16: "Dziś 16:00"
        case .tomorrow10: "Jutro 10:00"
        case .monday10: "W poniedziałek 10:00"
        }
    }

    /// `nil` when the option makes no sense now (16:00 has already passed).
    func date(now: Date = .now, calendar: Calendar = .current) -> Date? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .inAnHour:
            // Rounded up to the next 5 minutes – easier to read than 14:07.
            let target = now.addingTimeInterval(3_600)
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: target)
            let wholeMinute = calendar.date(from: parts) ?? target
            let minute = parts.minute ?? 0
            return calendar.date(byAdding: .minute, value: (5 - minute % 5) % 5, to: wholeMinute) ?? wholeMinute
        case .today16:
            let date = calendar.at(hour: 16, on: today)
            return date > now ? date : nil
        case .tomorrow10:
            return calendar.at(hour: 10, on: calendar.adding(days: 1, to: today))
        case .monday10:
            var day = calendar.adding(days: 1, to: today)
            while calendar.component(.weekday, from: day) != 2 {
                day = calendar.adding(days: 1, to: day)
            }
            return calendar.at(hour: 10, on: day)
        }
    }
}
