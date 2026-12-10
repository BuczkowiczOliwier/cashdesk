import Foundation
import SwiftData

/// A rendered message ready to copy or open in Mail.
struct ComposedMessage: Equatable {
    var recipient: String
    var subject: String
    var body: String

    /// Plain-text version with the e-mail signature under the body (used when rich text is not possible).
    func appendingSignature(_ signature: String) -> ComposedMessage {
        let trimmed = signature.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return self }
        var copy = self
        copy.body = body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\n" + trimmed
        return copy
    }

    /// `mailto:` link understood by Mail (and any default mail client).
    var mailtoURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipient
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }
}

/// Composes template messages and records them in the client history.
struct MessageService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: () -> Date = { .now }

    func compose(_ template: MessageTemplate, for client: Client, myName: String) -> ComposedMessage {
        let templateContext = TemplateContext(client: client, myName: myName)
        return ComposedMessage(
            recipient: client.email.trimmed,
            subject: TemplateRenderer.subject(for: templateContext),
            body: TemplateRenderer.render(template.body, with: templateContext)
        )
    }

    /// After sending: history entry, stage moves forward, follow-up scheduled
    /// (+3 days; offers: „Zadzwonić w sprawie oferty” in 2 days and stage „Oferta wysłana”).
    @discardableResult
    func recordSent(_ template: MessageTemplate, to client: Client) -> StageChangeOutcome {
        let clients = ClientService(context: context, calendar: calendar, now: now)
        let kind = template.kind
        var outcome = clients.addActivity(
            to: client,
            type: kind.activityType,
            text: "Wysłano wiadomość: \(template.name)"
        ).outcome

        if kind == .offer, client.stage.isOpen, client.stage.order < PipelineStage.offer.order {
            outcome = clients.changeStage(client, to: .offer)
        }

        let followUp = calendar.adding(days: kind.followUpDays, to: calendar.startOfDay(for: now()))
        clients.setNextStep(client, action: kind.followUpAction, date: followUp)
        return outcome
    }
}
