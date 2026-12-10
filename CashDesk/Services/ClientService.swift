import Foundation
import SwiftData

/// Data for a new client coming from the quick-add sheet.
struct ClientDraft {
    var company = ""
    var person = ""
    var phone = ""
    var email = ""
    var city = ""
    var website = ""
    var address = ""
    var mapsURL = ""
    var industry = ""
    /// Text of the first history entry („Dodano z Map” for clients pasted from a map).
    var historyNote = "Dodano klienta"
    var source: LeadSource = .googleMaps
    var packageName: String?
    var value: Double = 0
    var stage: PipelineStage = .new
    var nextAction = "Pierwszy kontakt"
    var nextDate: Date? = .now

    var isValid: Bool { !company.trimmed.isEmpty }
}

/// Result of a stage change, used by the UI to celebrate the first win.
struct StageChangeOutcome: Equatable {
    var didChange = false
    var isFirstWin = false
    var createdPayments = 0
}

/// Business rules around clients: creation, stage changes, history and next steps.
struct ClientService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    init(context: ModelContext, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.calendar = calendar
        self.now = now
    }

    private var payments: PaymentService {
        PaymentService(context: context, calendar: calendar, now: now)
    }

    // MARK: Create & delete

    @discardableResult
    func create(from draft: ClientDraft) -> Client {
        let date = now()
        let client = Client(
            company: draft.company.trimmed,
            person: draft.person.trimmed,
            phone: draft.phone.trimmed,
            email: draft.email.trimmed,
            website: draft.website.trimmed,
            city: draft.city.trimmed,
            industry: draft.industry.trimmed,
            source: draft.source,
            stage: .new,
            value: draft.value,
            nextAction: draft.nextAction.trimmed,
            nextDate: draft.nextDate.map { calendar.startOfDay(for: $0) },
            createdAt: date,
            packageName: draft.packageName
        )
        client.address = draft.address.trimmed
        client.mapsURL = draft.mapsURL.trimmed
        context.insert(client)
        let note = draft.historyNote.trimmed
        context.add(Activity(type: .system, text: note.isEmpty ? "Dodano klienta" : note, date: date), to: client)
        if draft.stage != .new {
            changeStage(client, to: draft.stage)
        }
        return client
    }

    func delete(_ client: Client) {
        context.delete(client)
        try? context.save()
    }

    func deleteAllClients() {
        for client in context.fetchAll(Client.self) {
            context.delete(client)
        }
        try? context.save()
    }

    // MARK: Stage

    /// Moves the client to `stage` and applies every automatic rule:
    /// history entry, reached stages, win date + default payment plan, close date and lost reason.
    @discardableResult
    func changeStage(_ client: Client, to stage: PipelineStage, lostReason: LostReason? = nil) -> StageChangeOutcome {
        let oldStage = client.stage
        guard oldStage != stage else {
            if stage == .lost, let lostReason, client.lostReason != lostReason {
                client.lostReason = lostReason
                touch(client)
            }
            return StageChangeOutcome()
        }

        let date = now()
        var outcome = StageChangeOutcome(didChange: true)
        client.stage = stage
        markReached(stage, for: client)

        switch stage {
        case .lost:
            client.closedAt = date
            client.lostReason = lostReason ?? .other
        case .done:
            client.closedAt = date
            client.lostReason = nil
        default:
            client.closedAt = nil
            client.lostReason = nil
        }

        if stage.isWon && client.wonAt == nil {
            client.wonAt = date
            outcome.isFirstWin = true
            outcome.createdPayments = payments.createDefaultPlanIfNeeded(for: client)
        }
        // Moving back from a win keeps `wonAt`, so statistics (time to win, conversion) stay true.

        var text = "Etap: \(oldStage.title) → \(stage.title)"
        if stage == .lost, let reason = client.lostReason {
            text += " · powód: \(reason.title)"
        }
        context.add(Activity(type: .system, text: text, date: date), to: client)
        touch(client)
        return outcome
    }

    /// Every stage on the happy path up to `stage` counts as reached (a client who jumped
    /// straight to „W realizacji” has been contacted and received an offer).
    private func markReached(_ stage: PipelineStage, for client: Client) {
        if stage == .lost {
            client.markReached(.lost)
            return
        }
        for funnelStage in PipelineStage.funnel where funnelStage.order <= stage.order {
            client.markReached(funnelStage)
        }
    }

    // MARK: History

    /// Adds a user entry to the history. The first real contact moves a new lead forward
    /// („Do kontaktu” → „Skontaktowano”, or → „Oferta wysłana” for an offer).
    @discardableResult
    func addActivity(
        to client: Client,
        type: ActivityType,
        text: String,
        date: Date? = nil
    ) -> (activity: Activity, outcome: StageChangeOutcome) {
        let activity = context.add(Activity(type: type, text: text.trimmed, date: date ?? now()), to: client)
        var outcome = StageChangeOutcome()
        if client.stage == .new && type.isContact {
            outcome = changeStage(client, to: type == .offer ? .offer : .contacted)
        }
        touch(client)
        return (activity, outcome)
    }

    func deleteActivity(_ activity: Activity) {
        let client = activity.client
        context.remove(activity)
        if let client { touch(client) }
        try? context.save()
    }

    // MARK: Next step

    func setNextStep(_ client: Client, action: String, date: Date?) {
        client.nextAction = action
        client.nextDate = date.map { calendar.startOfDay(for: $0) }
        // A planned callback belongs to its day: moving the step by hand drops the exact time.
        if let callback = client.callbackAt, client.nextDate.map({ !calendar.isDate($0, inSameDayAs: callback) }) ?? true {
            client.callbackAt = nil
        }
        touch(client)
    }

    /// „✓ Zrobione”: records the finished step in the history and clears it.
    @discardableResult
    func completeNextStep(_ client: Client) -> StageChangeOutcome {
        let action = client.nextAction.trimmed
        let type = ActivityType.inferred(from: action)
        let text = action.isEmpty ? "Zrobione" : "Zrobione: \(action)"
        let outcome = addActivity(to: client, type: type, text: text).outcome
        client.nextAction = ""
        client.nextDate = nil
        client.callbackAt = nil
        touch(client)
        return outcome
    }

    /// Postpones the next step. An overdue step is moved relative to today, not to its old date.
    func snooze(_ client: Client, days: Int) {
        let today = calendar.startOfDay(for: now())
        let base = client.nextDate.map { max(calendar.startOfDay(for: $0), today) } ?? today
        client.nextDate = calendar.adding(days: days, to: base)
        client.callbackAt = nil
        touch(client)
    }

    /// Selecting a package sets the deal value to the package price.
    func applyPackage(_ package: Package?, to client: Client) {
        client.packageName = package?.name
        if let package { client.value = package.price }
        touch(client)
    }

    func touch(_ client: Client) {
        client.updatedAt = now()
    }
}
