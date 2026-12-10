import XCTest
import SwiftData
@testable import CashDesk

final class MapsCardParserTests: XCTestCase {
    // MARK: Example 1 – a card copied from Google Maps (rating, hours, category, buttons)

    func testGoogleMapsCardWithRatingHoursAndCategory() {
        let text = """
        Pizzeria Roma
        4,7
        ★★★★★
        (1 234)
        Pizzeria · $$
        Trasa
        Zapisz
        W pobliżu
        Udostępnij
        Otwarte ⋅ Zamknięcie: 22:00
        ul. Długa 5, 35-001 Rzeszów
        pizzeriaroma.pl
        +48 17 123 45 67
        2CFV+3J Rzeszów
        """
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Pizzeria Roma")
        XCTAssertEqual(card.address, "ul. Długa 5, 35-001 Rzeszów")
        XCTAssertEqual(card.city, "Rzeszów")
        XCTAssertEqual(card.phone, "+48 17 123 45 67")
        XCTAssertEqual(card.website, "pizzeriaroma.pl")
        XCTAssertEqual(card.industry, "Pizzeria")
        XCTAssertEqual(card.mapsURL, "")
        XCTAssertFalse(card.needsLookup)
    }

    func testGoogleMapsCardWithRatingOnOneLineAndMapsLinkKeptSeparately() {
        let text = """
        Salon Fryzjerski Anna
        4,9(87)
        Fryzjer
        Otwarte · Zamknięcie: 18:00
        Rynek 12, 37-700 Przemyśl
        https://maps.app.goo.gl/x7Ab3kLmN
        www.salon-anna.pl/
        600-100-200
        """
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Salon Fryzjerski Anna")
        XCTAssertEqual(card.address, "Rynek 12, 37-700 Przemyśl")
        XCTAssertEqual(card.city, "Przemyśl")
        XCTAssertEqual(card.phone, "+48 600 100 200")
        XCTAssertEqual(card.website, "salon-anna.pl")
        XCTAssertEqual(card.mapsURL, "https://maps.app.goo.gl/x7Ab3kLmN")
    }

    // MARK: Example 2 – a place shared from Apple Maps (address over two lines + country)

    func testAppleMapsCard() {
        let text = """
        Warsztat Samochodowy Kowalski
        Mechanik samochodowy · Otwarte
        Krakowska 18
        35-111 Rzeszów
        Polska
        +48 600 123 456
        https://www.warsztat-kowalski.pl
        https://maps.apple.com/?address=Krakowska%2018,%2035-111%20Rzesz%C3%B3w,%20Polska&ll=50.0412,21.9991&q=Warsztat%20Samochodowy%20Kowalski
        """
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Warsztat Samochodowy Kowalski")
        XCTAssertEqual(card.address, "Krakowska 18, 35-111 Rzeszów", "street + postal line joined, country dropped")
        XCTAssertEqual(card.city, "Rzeszów")
        XCTAssertEqual(card.phone, "+48 600 123 456")
        XCTAssertEqual(card.website, "warsztat-kowalski.pl")
        XCTAssertTrue(card.mapsURL.hasPrefix("https://maps.apple.com/"))
        XCTAssertEqual(card.industry, "Mechanik samochodowy")
    }

    // MARK: Example 3 – only an Apple Maps link

    func testAppleMapsLinkOnlyReadsNameAndAddressFromParameters() {
        let text = "https://maps.apple.com/?q=Kwiaciarnia%20R%C3%B3%C5%BCa&address=ul.%20Ko%C5%9Bciuszki%203,%2038-400%20Krosno&ll=49.6887,21.7706"
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Kwiaciarnia Róża")
        XCTAssertEqual(card.address, "ul. Kościuszki 3, 38-400 Krosno")
        XCTAssertEqual(card.city, "Krosno")
        XCTAssertEqual(card.website, "", "a map link is never the website")
        XCTAssertEqual(card.mapsURL, text)
        XCTAssertFalse(card.needsLookup)
    }

    func testAppleMapsLinkWithCoordinatesOnlyHasNoName() {
        let card = MapsCardParser.parse("https://maps.apple.com/?ll=50.0412,21.9991&q=50.0412,21.9991")
        XCTAssertEqual(card.name, "")
        XCTAssertTrue(card.needsLookup)
    }

    // MARK: Example 4 – only a short Google link

    func testShortGoogleLinkOnlyNeedsLookup() {
        let card = MapsCardParser.parse("  https://maps.app.goo.gl/AbCdEf12345  \n")
        XCTAssertEqual(card.mapsURL, "https://maps.app.goo.gl/AbCdEf12345")
        XCTAssertEqual(card.name, "")
        XCTAssertEqual(card.website, "")
        XCTAssertTrue(card.needsLookup)
        XCTAssertFalse(card.isEmpty)
    }

    func testLongGoogleLinkGivesTheNameFromThePlacePath() {
        let card = MapsCardParser.parse("https://www.google.com/maps/place/Pierogarnia+Babci+Zosi/@50.0371,22.0049,17z/data=!3m1")
        XCTAssertEqual(card.name, "Pierogarnia Babci Zosi")
        XCTAssertTrue(MapsCardParser.isMapsLink(URL(string: "https://goo.gl/maps/abc")!))
        XCTAssertFalse(MapsCardParser.isMapsLink(URL(string: "https://pizzeria.pl")!))
    }

    // MARK: Example 5 – a card without a website

    func testCardWithoutWebsite() {
        let text = """
        Zakład Szewski „Pod Butem”
        4,2 (16)
        Szewc
        Zamknięte ⋅ Otwarcie: pon. 9:00
        al. Rejtana 10, 35-310 Rzeszów
        123-456-789
        """
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Zakład Szewski „Pod Butem”")
        XCTAssertEqual(card.website, "")
        XCTAssertEqual(card.address, "al. Rejtana 10, 35-310 Rzeszów")
        XCTAssertEqual(card.phone, "+48 12 345 67 89", "123… is not a mobile prefix – written as a landline")
        XCTAssertEqual(card.mapsURL, "")
    }

    // MARK: Example 6 – numbers in the +48 format (and other Polish formats)

    func testPhoneWithCountryCode() {
        let text = """
        Studio Paznokci Glow
        Tel. +48 512-345-678
        os. Tysiąclecia 4, 31-610 Kraków
        """
        let card = MapsCardParser.parse(text)
        XCTAssertEqual(card.name, "Studio Paznokci Glow")
        XCTAssertEqual(card.phone, "+48 512 345 678")
        XCTAssertEqual(card.city, "Kraków")
    }

    func testPhoneNormalisation() {
        XCTAssertEqual(MapsCardParser.normalizePhone("+48 123 456 789"), "+48 12 345 67 89")
        XCTAssertEqual(MapsCardParser.normalizePhone("123-456-789"), "+48 12 345 67 89")
        XCTAssertEqual(MapsCardParser.normalizePhone("12 345 67 89"), "+48 12 345 67 89")
        XCTAssertEqual(MapsCardParser.normalizePhone("0048 600 100 200"), "+48 600 100 200")
        XCTAssertEqual(MapsCardParser.normalizePhone("+48600100200"), "+48 600 100 200")
        XCTAssertEqual(MapsCardParser.normalizePhone("(17) 853 22 11"), "+48 17 853 22 11")
        XCTAssertNil(MapsCardParser.normalizePhone("35-001"), "postal code")
        XCTAssertNil(MapsCardParser.normalizePhone("813-123-45-67"), "10 digits – NIP")
        XCTAssertNil(MapsCardParser.firstPhone(in: "NIP 813-123-45-67, otwarte 9:00–17:00"))
    }

    // MARK: Nothing recognised

    func testTextWithoutCompanyDataIsEmpty() {
        XCTAssertTrue(MapsCardParser.parse("").isEmpty)
        XCTAssertTrue(MapsCardParser.parse("   \n  ").isEmpty)
        XCTAssertTrue(MapsCardParser.parse("4,7\n(123)\nOtwarte ⋅ Zamknięcie: 18:00").isEmpty)
    }

    func testEmailIsNotTheWebsite() {
        let card = MapsCardParser.parse("Kancelaria Nowak\nbiuro@kancelaria-nowak.pl\nkancelaria-nowak.pl")
        XCTAssertEqual(card.name, "Kancelaria Nowak")
        XCTAssertEqual(card.website, "kancelaria-nowak.pl")
    }

    // MARK: Duplicates

    func testDuplicatesBySamePhoneOrSimilarName() {
        let store = TestStore()
        let roma = store.makeClient("Pizzeria Roma s.c.")
        roma.phone = "17 123 45 67"
        let other = store.makeClient("Kwiaciarnia Róża")
        other.phone = "600 000 001"
        let clients = store.context.fetchAll(Client.self)

        XCTAssertEqual(DuplicateDetector.duplicates(name: "Inna nazwa", phone: "+48 17 123 45 67", in: clients).map(\.company), ["Pizzeria Roma s.c."])
        XCTAssertEqual(DuplicateDetector.duplicates(name: "PIZZERIA ROMA", phone: "", in: clients).map(\.company), ["Pizzeria Roma s.c."])
        XCTAssertEqual(DuplicateDetector.duplicates(name: "Kwiaciarnia Roza", phone: "", in: clients).map(\.company), ["Kwiaciarnia Róża"])
        XCTAssertTrue(DuplicateDetector.duplicates(name: "Piekarnia Sowa", phone: "+48 500 600 700", in: clients).isEmpty)
        XCTAssertTrue(DuplicateDetector.isSimilarName("Salon Fryzjerski Anna", "Salon Fryzjerski Ania"))
        XCTAssertFalse(DuplicateDetector.isSimilarName("Bar", "Bank"))
    }
}
