import Foundation
import SwiftData

/// Inserting children through these helpers keeps both sides of a relationship in sync.
extension ModelContext {
    @discardableResult
    func add(_ activity: Activity, to client: Client) -> Activity {
        insert(activity)
        activity.client = client
        if !client.activities.contains(where: { $0.id == activity.id }) {
            client.activities.append(activity)
        }
        return activity
    }

    @discardableResult
    func add(_ payment: Payment, to client: Client) -> Payment {
        insert(payment)
        payment.client = client
        if !client.payments.contains(where: { $0.id == payment.id }) {
            client.payments.append(payment)
        }
        return payment
    }

    @discardableResult
    func add(_ attachment: Attachment, to client: Client) -> Attachment {
        insert(attachment)
        attachment.client = client
        if !client.attachments.contains(where: { $0.id == attachment.id }) {
            client.attachments.append(attachment)
        }
        return attachment
    }

    func remove(_ attachment: Attachment) {
        attachment.client?.attachments.removeAll { $0.id == attachment.id }
        delete(attachment)
    }

    func remove(_ activity: Activity) {
        activity.client?.activities.removeAll { $0.id == activity.id }
        delete(activity)
    }

    func remove(_ payment: Payment) {
        payment.client?.payments.removeAll { $0.id == payment.id }
        delete(payment)
    }

    func fetchAll<T: PersistentModel>(_ type: T.Type) -> [T] {
        (try? fetch(FetchDescriptor<T>())) ?? []
    }
}
