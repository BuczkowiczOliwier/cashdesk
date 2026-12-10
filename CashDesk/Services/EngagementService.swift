import Foundation
import SwiftData

/// Colour state of a project deadline.
enum DeadlineStatus: Equatable {
    case none
    case normal
    /// Less than 3 days left (today included).
    case soon
    case overdue
}

/// A domain or hosting renewal of a client in Opieka.
struct CareRenewal: Identifiable, Equatable {
    enum Kind: String {
        case domain, hosting

        var title: String { self == .domain ? "Domena" : "Hosting" }
        var symbol: String { self == .domain ? "globe" : "server.rack" }
    }

    let clientID: UUID
    let company: String
    let kind: Kind
    let date: Date

    var id: String { clientID.uuidString + kind.rawValue }
}

struct CareSummary: Equatable {
    var clientCount = 0
    /// Σ monthly fees of every client in Opieka.
    var monthlyRevenue: Double = 0
    /// Renewals from today on, soonest first.
    var upcomingRenewals: [CareRenewal] = []
}

/// Moving clients between Potencjalni → Realizacje → Opieka, project phases, checklist,
/// payment status and care records. Every move writes a history entry.
struct EngagementService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    init(context: ModelContext, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.context = context
        self.calendar = calendar
        self.now = now
    }

    static let defaultTasks = [
        "Logo, zdjęcia i teksty od klienta",
        "Domena i hosting",
        "Projekt strony głównej",
        "Formularz kontaktowy i mapa",
        "Test na telefonie",
        "Wizytówka Google – link do strony"
    ]

    /// Days before a domain/hosting renewal when the reminder arrives.
    static let renewalReminderDays = 14

    private var clients: ClientService {
        ClientService(context: context, calendar: calendar, now: now)
    }

    private var payments: PaymentService {
        PaymentService(context: context, calendar: calendar, now: now)
    }

    // MARK: Moves

    /// „Przenieś do Realizacji” / „Wygrany → Rozpocznij realizację”. The deal becomes won
    /// („W realizacji”), which also creates the 50/50 payment plan on the first win.
    @discardableResult
    func moveToRealization(_ client: Client) -> StageChangeOutcome {
        guard client.engagement != .realization else { return StageChangeOutcome() }
        let from = client.engagement
        var outcome = StageChangeOutcome()
        if client.stage != .inProgress {
            outcome = clients.changeStage(client, to: .inProgress)
        }
        client.engagement = .realization
        client.callbackAt = nil
        if client.projectPhaseRaw == nil || from == .care { client.projectPhase = .brief }
        if client.projectTasksJSON == nil {
            client.projectTasks = Self.defaultTasks.map { ProjectTask(title: $0) }
        }
        log(client, "Przeniesiono: \(from.title) → Realizacja")
        return outcome
    }

    /// „Przenieś do Opieki”. Fee and start date are optional (can be filled in later).
    @discardableResult
    func moveToCare(_ client: Client, monthlyFee: Double? = nil, startDate: Date? = nil) -> StageChangeOutcome {
        let from = client.engagement
        var outcome = StageChangeOutcome()
        if client.stage != .done {
            outcome = clients.changeStage(client, to: .done)
        }
        client.engagement = .care
        client.callbackAt = nil
        if client.projectPhaseRaw != nil { client.projectPhase = .published }
        if let monthlyFee { client.careMonthlyFee = max(0, monthlyFee) }
        client.careStartDate = calendar.startOfDay(for: startDate ?? client.careStartDate ?? now())
        if client.publishedURL.trimmed.isEmpty { client.publishedURL = client.website }

        var text = "Przeniesiono: \(from.title) → Opieka"
        if client.careMonthlyFee > 0 { text += " · abonament \(Formatters.currency(client.careMonthlyFee)) / mies." }
        if let start = client.careStartDate { text += " · od \(Formatters.mediumDate(start))" }
        guard from != .care else { return outcome }
        log(client, text)
        return outcome
    }

    /// „Cofnij do potencjalnych”: back to the pipeline (a won deal returns to „Negocjacje”).
    func moveToProspects(_ client: Client) {
        guard client.engagement != .prospect else { return }
        let from = client.engagement
        if client.stage.isWon {
            clients.changeStage(client, to: .negotiation)
        }
        client.engagement = .prospect
        log(client, "Przeniesiono: \(from.title) → Potencjalny")
    }

    /// Generic move used by menus and drag & drop.
    @discardableResult
    func move(_ client: Client, to engagement: ClientEngagement) -> StageChangeOutcome {
        switch engagement {
        case .prospect:
            moveToProspects(client)
            return StageChangeOutcome()
        case .realization:
            return moveToRealization(client)
        case .care:
            return moveToCare(client)
        }
    }

    // MARK: Realizacje

    /// Returns `true` when the project has just been published – the UI then offers Opieka.
    @discardableResult
    func setPhase(_ phase: ProjectPhase, for client: Client) -> Bool {
        let old = client.projectPhaseRaw.flatMap(ProjectPhase.init(rawValue:))
        guard old != phase else { return false }
        client.projectPhase = phase
        log(client, "Etap prac: \(old?.title ?? ProjectPhase.brief.title) → \(phase.title)")
        return phase == .published
    }

    func setDeadline(_ date: Date?, for client: Client) {
        client.projectDeadline = date.map { calendar.startOfDay(for: $0) }
        clients.touch(client)
    }

    static func deadlineStatus(_ deadline: Date?, now: Date = .now, calendar: Calendar = .current) -> DeadlineStatus {
        guard let deadline else { return .none }
        let days = calendar.daysBetween(now, deadline)
        if days < 0 { return .overdue }
        if days < 3 { return .soon }
        return .normal
    }

    /// Derived from the payment plan, so the payments section of the client card and Realizacje always agree.
    static func paymentStatus(for client: Client) -> ProjectPaymentStatus {
        switch PipelineBoard.paymentProgress(for: client) {
        case .paid: .paidInFull
        case .partial: .deposit
        case .noPlan, .unpaid: .waiting
        }
    }

    /// Whether the status can be set (a plan exists or can be created from the project amount).
    static func canSetPaymentStatus(for client: Client) -> Bool {
        !client.payments.isEmpty || client.value > 0
    }

    /// Marks payments of the plan: „Czeka” – none, „Zaliczka” – the first one, „Zapłacone” – all.
    func setPaymentStatus(_ status: ProjectPaymentStatus, for client: Client) {
        payments.createDefaultPlanIfNeeded(for: client)
        let plan = client.sortedPayments
        guard !plan.isEmpty else { return }
        for (index, payment) in plan.enumerated() {
            let paid: Bool = switch status {
            case .waiting: false
            case .deposit: index == 0
            case .paidInFull: true
            }
            payments.setPaid(payment, paid)
        }
    }

    // MARK: Checklist

    func addTask(_ title: String, to client: Client) {
        let trimmed = title.trimmed
        guard !trimmed.isEmpty else { return }
        client.projectTasks.append(ProjectTask(title: trimmed))
        clients.touch(client)
    }

    func toggleTask(_ id: UUID, of client: Client) {
        var tasks = client.projectTasks
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[index].isDone.toggle()
        client.projectTasks = tasks
        clients.touch(client)
    }

    func removeTask(_ id: UUID, from client: Client) {
        client.projectTasks.removeAll { $0.id == id }
        clients.touch(client)
    }

    // MARK: Opieka

    /// „Zapisz aktualizację”: last update date and a history entry with what was done.
    func recordCareUpdate(_ client: Client, note: String) {
        let date = now()
        client.lastCareUpdate = date
        let trimmed = note.trimmed
        context.add(Activity(type: .note, text: trimmed.isEmpty ? "Opieka: aktualizacja strony" : "Opieka: \(trimmed)", date: date), to: client)
        clients.touch(client)
    }

    // MARK: Lists

    /// Realizacje sorted by the nearest deadline (no deadline last).
    static func realizationClients(_ clients: [Client]) -> [Client] {
        clients.filter { $0.engagement == .realization }.sorted { lhs, rhs in
            switch (lhs.projectDeadline, rhs.projectDeadline) {
            case let (left?, right?): left == right ? byCompany(lhs, rhs) : left < right
            case (.some, .none): true
            case (.none, .some): false
            case (.none, .none): byCompany(lhs, rhs)
            }
        }
    }

    static func careClients(_ clients: [Client]) -> [Client] {
        clients.filter { $0.engagement == .care }.sorted(by: byCompany)
    }

    static func count(_ clients: [Client], in engagement: ClientEngagement) -> Int {
        clients.reduce(0) { $0 + ($1.engagement == engagement ? 1 : 0) }
    }

    static func careSummary(_ clients: [Client], now: Date = .now, calendar: Calendar = .current) -> CareSummary {
        let care = careClients(clients)
        let today = calendar.startOfDay(for: now)
        var renewals: [CareRenewal] = []
        for client in care {
            if let date = client.domainRenewal, calendar.startOfDay(for: date) >= today {
                renewals.append(CareRenewal(clientID: client.id, company: client.company, kind: .domain, date: date))
            }
            if let date = client.hostingRenewal, calendar.startOfDay(for: date) >= today {
                renewals.append(CareRenewal(clientID: client.id, company: client.company, kind: .hosting, date: date))
            }
        }
        renewals.sort { $0.date == $1.date ? $0.company < $1.company : $0.date < $1.date }
        return CareSummary(
            clientCount: care.count,
            monthlyRevenue: care.reduce(0) { $0 + $1.careMonthlyFee },
            upcomingRenewals: renewals
        )
    }

    /// Won deals („W realizacji”) that are not in Realizacje – e.g. clients from before this feature.
    static func wonProspects(_ clients: [Client]) -> [Client] {
        clients.filter { $0.engagement == .prospect && $0.stage == .inProgress }.sorted(by: byCompany)
    }

    private static func byCompany(_ lhs: Client, _ rhs: Client) -> Bool {
        lhs.company.localizedStandardCompare(rhs.company) == .orderedAscending
    }

    private func log(_ client: Client, _ text: String) {
        context.add(Activity(type: .system, text: text, date: now()), to: client)
        clients.touch(client)
    }
}
