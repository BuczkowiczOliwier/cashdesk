import Foundation
import SwiftData

@Model
final class Client {
    @Attribute(.unique) var id: UUID
    var company: String
    var person: String
    var phone: String
    var email: String
    var website: String
    var city: String
    var industry: String
    var sourceRaw: String
    var stageRaw: String
    var value: Double
    var notes: String
    var nextAction: String
    var nextDate: Date?
    var createdAt: Date
    var updatedAt: Date
    var wonAt: Date?
    var closedAt: Date?
    var lostReasonRaw: String?
    /// Every stage the client has ever reached – keeps the funnel statistic true after a loss.
    var reachedStagesRaw: [String]
    /// Name of the sold package (a snapshot, so renaming a package does not rewrite history).
    var packageName: String?

    // MARK: Calling mode, Maps import and engagement
    // Optional with a `nil` default so SwiftData migrates older stores automatically (lightweight
    // migration). The typed accessors below read `nil` as the neutral value (engagement `nil` = prospect).

    var engagementRaw: String? = nil
    /// Street address („ul. Długa 5, 35-001 Rzeszów”).
    var addressRaw: String? = nil
    /// Link to the place in Google Maps / Apple Maps.
    var mapsURLRaw: String? = nil
    /// Sales arguments for this one client, shown next to the global call script.
    var salesPitchRaw: String? = nil
    /// Unanswered calls in a row („Nie odebrał”); reset by a real conversation.
    var callAttemptsRaw: Int? = nil
    /// Exact time of a planned „Oddzwonić”.
    var callbackAt: Date? = nil
    var lastCallAt: Date? = nil
    /// Free text for the lost reason „Inny…”.
    var lostReasonNote: String? = nil

    var projectPhaseRaw: String? = nil
    var projectDeadline: Date? = nil
    /// `[ProjectTask]` as JSON.
    var projectTasksJSON: String? = nil

    var careStartDate: Date? = nil
    var careMonthlyFeeRaw: Double? = nil
    var publishedURLRaw: String? = nil
    var domainRenewal: Date? = nil
    var hostingRenewal: Date? = nil
    var lastCareUpdate: Date? = nil
    var careNotesRaw: String? = nil

    @Relationship(deleteRule: .cascade, inverse: \Activity.client)
    var activities: [Activity] = []

    @Relationship(deleteRule: .cascade, inverse: \Payment.client)
    var payments: [Payment] = []

    @Relationship(deleteRule: .cascade, inverse: \Attachment.client)
    var attachments: [Attachment] = []

    init(
        id: UUID = UUID(),
        company: String,
        person: String = "",
        phone: String = "",
        email: String = "",
        website: String = "",
        city: String = "",
        industry: String = "",
        source: LeadSource = .other,
        stage: PipelineStage = .new,
        value: Double = 0,
        notes: String = "",
        nextAction: String = "",
        nextDate: Date? = nil,
        createdAt: Date = .now,
        packageName: String? = nil
    ) {
        self.id = id
        self.company = company
        self.person = person
        self.phone = phone
        self.email = email
        self.website = website
        self.city = city
        self.industry = industry
        self.sourceRaw = source.rawValue
        self.stageRaw = stage.rawValue
        self.value = value
        self.notes = notes
        self.nextAction = nextAction
        self.nextDate = nextDate
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.reachedStagesRaw = [stage.rawValue]
        self.packageName = packageName
    }
}

// MARK: - Typed accessors

extension Client {
    var stage: PipelineStage {
        get { PipelineStage(rawValue: stageRaw) ?? .new }
        set { stageRaw = newValue.rawValue }
    }

    var source: LeadSource {
        get { LeadSource(rawValue: sourceRaw) ?? .other }
        set { sourceRaw = newValue.rawValue }
    }

    var lostReason: LostReason? {
        get { lostReasonRaw.flatMap(LostReason.init(rawValue:)) }
        set { lostReasonRaw = newValue?.rawValue }
    }

    var engagement: ClientEngagement {
        get { engagementRaw.flatMap(ClientEngagement.init(rawValue:)) ?? .prospect }
        set { engagementRaw = newValue == .prospect ? nil : newValue.rawValue }
    }

    var projectPhase: ProjectPhase {
        get { projectPhaseRaw.flatMap(ProjectPhase.init(rawValue:)) ?? .brief }
        set { projectPhaseRaw = newValue.rawValue }
    }

    var address: String {
        get { addressRaw ?? "" }
        set { addressRaw = newValue.isEmpty ? nil : newValue }
    }

    var mapsURL: String {
        get { mapsURLRaw ?? "" }
        set { mapsURLRaw = newValue.isEmpty ? nil : newValue }
    }

    var salesPitch: String {
        get { salesPitchRaw ?? "" }
        set { salesPitchRaw = newValue.isEmpty ? nil : newValue }
    }

    var callAttempts: Int {
        get { callAttemptsRaw ?? 0 }
        set { callAttemptsRaw = newValue == 0 ? nil : newValue }
    }

    var careMonthlyFee: Double {
        get { careMonthlyFeeRaw ?? 0 }
        set { careMonthlyFeeRaw = newValue == 0 ? nil : newValue }
    }

    var publishedURL: String {
        get { publishedURLRaw ?? "" }
        set { publishedURLRaw = newValue.isEmpty ? nil : newValue }
    }

    var careNotes: String {
        get { careNotesRaw ?? "" }
        set { careNotesRaw = newValue.isEmpty ? nil : newValue }
    }

    var projectTasks: [ProjectTask] {
        get {
            guard let json = projectTasksJSON, let data = json.data(using: .utf8) else { return [] }
            return (try? JSONDecoder().decode([ProjectTask].self, from: data)) ?? []
        }
        set {
            guard !newValue.isEmpty, let data = try? JSONEncoder().encode(newValue) else {
                projectTasksJSON = nil
                return
            }
            projectTasksJSON = String(decoding: data, as: UTF8.self)
        }
    }

    var reachedStages: Set<PipelineStage> {
        Set(reachedStagesRaw.compactMap(PipelineStage.init(rawValue:)))
    }

    /// Marks the client as edited, at most once a minute – keystrokes in the card
    /// would otherwise write to the store (and refresh every list) on each key press.
    func touchIfStale(now: Date = .now) {
        if now.timeIntervalSince(updatedAt) > 60 { updatedAt = now }
    }

    func markReached(_ stage: PipelineStage) {
        guard !reachedStagesRaw.contains(stage.rawValue) else { return }
        reachedStagesRaw.append(stage.rawValue)
    }
}

// MARK: - Derived values

extension Client {
    /// Value weighted by the probability of the current stage.
    var weightedValue: Double { value * stage.probability }

    var hasNextStep: Bool { nextDate != nil }

    var displayPerson: String { person.trimmingCharacters(in: .whitespaces) }

    var subtitle: String {
        [displayPerson, city].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var paidAmount: Double { payments.filter(\.isPaid).reduce(0) { $0 + $1.amount } }
    var paymentsTotal: Double { payments.reduce(0) { $0 + $1.amount } }
    var unpaidAmount: Double { paymentsTotal - paidAmount }

    var sortedActivities: [Activity] {
        activities.sorted { $0.date > $1.date }
    }

    var sortedPayments: [Payment] {
        payments.sorted { $0.dueDate < $1.dueDate }
    }

    func isNextStepOverdue(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let nextDate else { return false }
        return calendar.startOfDay(for: nextDate) < calendar.startOfDay(for: now)
    }

    /// Text searched by the clients list.
    var searchableText: String {
        ([company, person, city, industry, phone, email, notes, website, address] + attachments.map(\.fileName))
            .joined(separator: " ")
    }
}
