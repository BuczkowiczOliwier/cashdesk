import XCTest
import SwiftData
@testable import CashDesk

final class CSVExporterTests: XCTestCase {
    func testCSVHasBOMHeaderAndEscapedFields() {
        let store = TestStore()
        let client = store.makeClient("Hotel „Pod Lipą”; Spa", stage: .offer, value: 3_500)
        client.notes = "Mówi: \"za drogo\"\ndrugi wiersz"
        client.person = "Anna"

        let csv = CSVExporter.csv(for: [client], calendar: TestDates.calendar)
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}Firma;Osoba;Telefon;"))
        let lines = csv.dropFirst().components(separatedBy: "\r\n")
        XCTAssertEqual(lines.count, 3, "header, one row, trailing empty")
        XCTAssertTrue(lines[1].hasPrefix("\"Hotel „Pod Lipą”; Spa\";Anna;"))
        XCTAssertTrue(lines[1].contains(";Oferta wysłana;"))
        XCTAssertTrue(lines[1].contains(";3500;"))
        XCTAssertTrue(lines[1].hasSuffix("\"Mówi: \"\"za drogo\"\"\ndrugi wiersz\""))
    }

    func testDataIsUTF8() {
        let data = CSVExporter.data(for: [])
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
    }
}
