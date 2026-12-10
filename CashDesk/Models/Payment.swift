import Foundation
import SwiftData

@Model
final class Payment {
    @Attribute(.unique) var id: UUID
    var label: String
    var amount: Double
    var dueDate: Date
    var isPaid: Bool
    var paidAt: Date?
    var client: Client?

    init(
        id: UUID = UUID(),
        label: String,
        amount: Double,
        dueDate: Date,
        isPaid: Bool = false,
        paidAt: Date? = nil
    ) {
        self.id = id
        self.label = label
        self.amount = amount
        self.dueDate = dueDate
        self.isPaid = isPaid
        self.paidAt = paidAt
    }
}

extension Payment {
    func isOverdue(now: Date = .now, calendar: Calendar = .current) -> Bool {
        !isPaid && calendar.startOfDay(for: dueDate) < calendar.startOfDay(for: now)
    }
}
