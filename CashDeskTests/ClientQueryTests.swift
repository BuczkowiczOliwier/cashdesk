import XCTest
import SwiftData
@testable import CashDesk

final class ClientQueryTests: XCTestCase {
    func testFiltersAndCounts() {
        let store = TestStore()
        store.makeClient("A", stage: .new)
        store.makeClient("B", stage: .offer)
        store.makeClient("C", stage: .done)
        store.makeClient("D", stage: .lost)
        let clients = store.context.fetchAll(Client.self)

        XCTAssertEqual(ClientQuery.count(clients, filter: .active), 2)
        XCTAssertEqual(ClientQuery.count(clients, filter: .all), 4)
        XCTAssertEqual(ClientQuery.apply(clients, filter: .stage(.done), search: "").map(\.company), ["C"])
        XCTAssertEqual(ClientFilter.allFilters.count, 9)
    }

    func testSearchIsDiacriticInsensitiveAndCoversAllFields() {
        let store = TestStore()
        let client = store.makeClient("Kwiaciarnia Różany Ogród")
        client.city = "Łódź"
        client.person = "Magdalena Kaczmarek"
        client.industry = "Kwiaciarnia"
        client.phone = "+48 600 123 456"
        client.email = "magda@ogrod.pl"
        client.notes = "Brak certyfikatu SSL"

        for query in ["rozany", "LODZ", "magdalena kaczmarek", "600123", "ogrod.pl", "certyfikatu", "kwiaciarnia lodz"] {
            XCTAssertTrue(ClientQuery.matches(client, search: query), query)
        }
        XCTAssertFalse(ClientQuery.matches(client, search: "piekarnia"))
        XCTAssertTrue(ClientQuery.matches(client, search: "   "))
    }
}
