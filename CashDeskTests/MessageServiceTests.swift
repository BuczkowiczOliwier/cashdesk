import XCTest
import SwiftData
@testable import CashDesk

final class MessageServiceTests: XCTestCase {
    private func service(_ store: TestStore) -> MessageService {
        MessageService(context: store.context, calendar: TestDates.calendar, now: { TestDates.now })
    }

    func testSendingFirstContactMovesNewLeadAndSchedulesFollowUp() {
        let store = TestStore()
        let client = store.makeClient(stage: .new)
        let template = MessageTemplate(name: "Pierwszy kontakt", body: "x", sortOrder: 0, kind: .firstContact)
        store.context.insert(template)

        service(store).recordSent(template, to: client)

        XCTAssertEqual(client.stage, .contacted)
        XCTAssertEqual(client.nextAction, "Follow-up")
        XCTAssertEqual(client.nextDate, TestDates.calendar.startOfDay(for: TestDates.days(3)))
        XCTAssertTrue(client.activities.contains { $0.type == .email && $0.text == "Wysłano wiadomość: Pierwszy kontakt" })
    }

    func testSendingOfferMovesToOfferAndSchedulesCallInTwoDays() {
        let store = TestStore()
        let client = store.makeClient(stage: .contacted)
        let template = MessageTemplate(name: "Oferta", body: "x", sortOrder: 0, kind: .offer)
        store.context.insert(template)

        service(store).recordSent(template, to: client)

        XCTAssertEqual(client.stage, .offer)
        XCTAssertEqual(client.nextAction, "Zadzwonić w sprawie oferty")
        XCTAssertEqual(client.nextDate, TestDates.calendar.startOfDay(for: TestDates.days(2)))
    }

    func testOfferDoesNotMoveClientBackwards() {
        let store = TestStore()
        let client = store.makeClient(stage: .negotiation)
        let template = MessageTemplate(name: "Oferta", body: "x", sortOrder: 0, kind: .offer)
        store.context.insert(template)
        service(store).recordSent(template, to: client)
        XCTAssertEqual(client.stage, .negotiation)
    }

    func testComposeBuildsMailtoURL() throws {
        let store = TestStore()
        let client = store.makeClient("Hotel „Zakątek” & Spa")
        client.email = "biuro@zakatek.pl"
        let template = MessageTemplate(name: "T", body: "Dzień dobry {osoba},\n{firma}", sortOrder: 0)
        let message = service(store).compose(template, for: client, myName: "Jan")

        XCTAssertEqual(message.subject, "Strona internetowa dla Hotel „Zakątek” & Spa")
        XCTAssertEqual(message.body, "Dzień dobry,\nHotel „Zakątek” & Spa")
        let url = try XCTUnwrap(message.mailtoURL)
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, "biuro@zakatek.pl")
        XCTAssertEqual(components.queryItems?.first { $0.name == "body" }?.value, message.body)
    }
}

final class SignatureTextTests: XCTestCase {
    func testPlainSignatureIsAppendedUnderTheBody() {
        let message = ComposedMessage(recipient: "a@b.pl", subject: "S", body: "Dzień dobry,\ntreść\n\n")
        XCTAssertEqual(message.appendingSignature("  Jan Kowalski\nstrony-www.pl \n").body,
                       "Dzień dobry,\ntreść\n\nJan Kowalski\nstrony-www.pl")
        XCTAssertEqual(message.appendingSignature("   "), message)
    }
}
