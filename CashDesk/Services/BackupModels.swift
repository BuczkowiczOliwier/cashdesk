import Foundation

/// Codable snapshot of the whole database (version 1).
struct BackupFile: Codable, Equatable {
    static let currentVersion = 1

    var version: Int = BackupFile.currentVersion
    var exportedAt: Date
    var clients: [ClientRecord]
    var templates: [TemplateRecord]
    var packages: [PackageRecord]
}

struct ClientRecord: Codable, Equatable {
    var id: UUID
    var company: String
    var person: String
    var phone: String
    var email: String
    var website: String
    var city: String
    var industry: String
    var source: String
    var stage: String
    var value: Double
    var notes: String
    var nextAction: String
    var nextDate: Date?
    var createdAt: Date
    var updatedAt: Date
    var wonAt: Date?
    var closedAt: Date?
    var lostReason: String?
    var reachedStages: [String]
    var packageName: String?
    var activities: [ActivityRecord]
    var payments: [PaymentRecord]
    /// Optional so backups made before attachments existed still decode.
    var attachments: [AttachmentRecord]?

    // Optional so that backups written before these fields existed still decode.
    var engagement: String?
    var address: String?
    var mapsURL: String?
    var salesPitch: String?
    var callAttempts: Int?
    var callbackAt: Date?
    var lastCallAt: Date?
    var lostReasonNote: String?
    var projectPhase: String?
    var projectDeadline: Date?
    var projectTasks: [ProjectTask]?
    var careStartDate: Date?
    var careMonthlyFee: Double?
    var publishedURL: String?
    var domainRenewal: Date?
    var hostingRenewal: Date?
    var lastCareUpdate: Date?
    var careNotes: String?
}

struct AttachmentRecord: Codable, Equatable {
    var id: UUID
    var fileName: String
    var contentType: String
    var byteCount: Int
    var addedAt: Date
    /// The file itself (base64 in JSON). `nil` in automatic daily backups, which store only the list.
    var data: Data?
}

struct ActivityRecord: Codable, Equatable {
    var id: UUID
    var type: String
    var text: String
    var date: Date
}

struct PaymentRecord: Codable, Equatable {
    var id: UUID
    var label: String
    var amount: Double
    var dueDate: Date
    var isPaid: Bool
    var paidAt: Date?
}

struct TemplateRecord: Codable, Equatable {
    var id: UUID
    var name: String
    var body: String
    var sortOrder: Int
    var kind: String
}

struct PackageRecord: Codable, Equatable {
    var id: UUID
    var name: String
    var price: Double
    var sortOrder: Int
}

// MARK: - Model → record

extension ClientRecord {
    init(_ client: Client, includeAttachmentData: Bool = true) {
        self.init(
            id: client.id, company: client.company, person: client.person, phone: client.phone,
            email: client.email, website: client.website, city: client.city, industry: client.industry,
            source: client.sourceRaw, stage: client.stageRaw, value: client.value, notes: client.notes,
            nextAction: client.nextAction, nextDate: client.nextDate, createdAt: client.createdAt,
            updatedAt: client.updatedAt, wonAt: client.wonAt, closedAt: client.closedAt,
            lostReason: client.lostReasonRaw, reachedStages: client.reachedStagesRaw,
            packageName: client.packageName,
            activities: client.activities
                .sorted { ($0.date, $0.id.uuidString) < ($1.date, $1.id.uuidString) }
                .map(ActivityRecord.init),
            payments: client.payments
                .sorted { ($0.dueDate, $0.id.uuidString) < ($1.dueDate, $1.id.uuidString) }
                .map(PaymentRecord.init),
            attachments: client.attachments
                .sorted { ($0.addedAt, $0.id.uuidString) < ($1.addedAt, $1.id.uuidString) }
                .map { AttachmentRecord($0, includeData: includeAttachmentData) }
        )
        engagement = client.engagementRaw
        address = client.addressRaw
        mapsURL = client.mapsURLRaw
        salesPitch = client.salesPitchRaw
        callAttempts = client.callAttemptsRaw
        callbackAt = client.callbackAt
        lastCallAt = client.lastCallAt
        lostReasonNote = client.lostReasonNote
        projectPhase = client.projectPhaseRaw
        projectDeadline = client.projectDeadline
        projectTasks = client.projectTasksJSON == nil ? nil : client.projectTasks
        careStartDate = client.careStartDate
        careMonthlyFee = client.careMonthlyFeeRaw
        publishedURL = client.publishedURLRaw
        domainRenewal = client.domainRenewal
        hostingRenewal = client.hostingRenewal
        lastCareUpdate = client.lastCareUpdate
        careNotes = client.careNotesRaw
    }

    func makeClient() -> Client {
        let client = Client(
            id: id, company: company, person: person, phone: phone, email: email, website: website,
            city: city, industry: industry, source: LeadSource(rawValue: source) ?? .other,
            stage: PipelineStage(rawValue: stage) ?? .new, value: value, notes: notes,
            nextAction: nextAction, nextDate: nextDate, createdAt: createdAt, packageName: packageName
        )
        client.updatedAt = updatedAt
        client.wonAt = wonAt
        client.closedAt = closedAt
        client.lostReasonRaw = lostReason
        client.reachedStagesRaw = reachedStages.isEmpty ? [client.stageRaw] : reachedStages
        client.engagementRaw = engagement
        client.addressRaw = address
        client.mapsURLRaw = mapsURL
        client.salesPitchRaw = salesPitch
        client.callAttemptsRaw = callAttempts
        client.callbackAt = callbackAt
        client.lastCallAt = lastCallAt
        client.lostReasonNote = lostReasonNote
        client.projectPhaseRaw = projectPhase
        client.projectDeadline = projectDeadline
        if let projectTasks { client.projectTasks = projectTasks }
        client.careStartDate = careStartDate
        client.careMonthlyFeeRaw = careMonthlyFee
        client.publishedURLRaw = publishedURL
        client.domainRenewal = domainRenewal
        client.hostingRenewal = hostingRenewal
        client.lastCareUpdate = lastCareUpdate
        client.careNotesRaw = careNotes
        return client
    }
}

extension ActivityRecord {
    init(_ activity: Activity) {
        self.init(id: activity.id, type: activity.typeRaw, text: activity.text, date: activity.date)
    }

    func makeActivity() -> Activity {
        Activity(id: id, type: ActivityType(rawValue: type) ?? .note, text: text, date: date)
    }
}

extension AttachmentRecord {
    init(_ attachment: Attachment, includeData: Bool) {
        self.init(id: attachment.id, fileName: attachment.fileName, contentType: attachment.contentType,
                  byteCount: attachment.byteCount, addedAt: attachment.addedAt,
                  data: includeData ? attachment.data : nil)
    }

    /// `nil` when the backup holds only the file list (nothing to restore).
    func makeAttachment() -> Attachment? {
        guard let data else { return nil }
        return Attachment(id: id, fileName: fileName, contentType: contentType, data: data, addedAt: addedAt)
    }
}

extension PaymentRecord {
    init(_ payment: Payment) {
        self.init(id: payment.id, label: payment.label, amount: payment.amount, dueDate: payment.dueDate,
                  isPaid: payment.isPaid, paidAt: payment.paidAt)
    }

    func makePayment() -> Payment {
        Payment(id: id, label: label, amount: amount, dueDate: dueDate, isPaid: isPaid, paidAt: paidAt)
    }
}

extension TemplateRecord {
    init(_ template: MessageTemplate) {
        self.init(id: template.id, name: template.name, body: template.body, sortOrder: template.sortOrder, kind: template.kindRaw)
    }

    func makeTemplate() -> MessageTemplate {
        MessageTemplate(id: id, name: name, body: body, sortOrder: sortOrder, kind: TemplateKind(rawValue: kind) ?? .custom)
    }
}

extension PackageRecord {
    init(_ package: Package) {
        self.init(id: package.id, name: package.name, price: package.price, sortOrder: package.sortOrder)
    }

    func makePackage() -> Package {
        Package(id: id, name: name, price: price, sortOrder: sortOrder)
    }
}
