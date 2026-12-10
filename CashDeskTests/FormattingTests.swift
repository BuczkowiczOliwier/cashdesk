import XCTest
@testable import CashDesk

final class FormattingTests: XCTestCase {
    func testCurrencyUsesPolishGrouping() {
        XCTAssertEqual(Formatters.currency(12_500).normalizedSpaces, "12 500 zł")
        XCTAssertEqual(Formatters.currency(0).normalizedSpaces, "0 zł")
        // Polish CLDR rule: four-digit numbers are not grouped.
        XCTAssertEqual(Formatters.currency(3_500).normalizedSpaces, "3500 zł")
    }

    func testRelativeDays() {
        let calendar = TestDates.calendar
        let now = TestDates.now
        XCTAssertEqual(Formatters.relativeDay(now, now: now, calendar: calendar), "Dziś")
        XCTAssertEqual(Formatters.relativeDay(TestDates.days(1), now: now, calendar: calendar), "Jutro")
        XCTAssertEqual(Formatters.relativeDay(TestDates.days(-1), now: now, calendar: calendar), "Wczoraj")
        XCTAssertEqual(Formatters.daysDistance(TestDates.days(3), now: now, calendar: calendar), "za 3 dni")
        XCTAssertEqual(Formatters.daysDistance(TestDates.days(-1), now: now, calendar: calendar), "1 dzień temu")
    }

    func testPolishPlurals() {
        XCTAssertEqual(PolishPlural.tasks(1), "1 zadanie")
        XCTAssertEqual(PolishPlural.tasks(3), "3 zadania")
        XCTAssertEqual(PolishPlural.tasks(5), "5 zadań")
        XCTAssertEqual(PolishPlural.tasks(12), "12 zadań")
        XCTAssertEqual(PolishPlural.tasks(22), "22 zadania")
        XCTAssertEqual(PolishPlural.followUps(4), "4 follow-upy")
        XCTAssertEqual(PolishPlural.contacts(6), "kontaktów")
    }

    func testSignedPercent() {
        XCTAssertTrue(Formatters.signedPercent(0.12).hasPrefix("+12"))
        XCTAssertTrue(Formatters.signedPercent(-0.08).hasPrefix("−8"))
    }
}

final class GreetingTests: XCTestCase {
    func testGreetingDependsOnHourAndUsesFirstName() {
        XCTAssertEqual(Greeting.text(hour: 8, name: "Jan Kowalski"), "Dzień dobry, Jan")
        XCTAssertEqual(Greeting.text(hour: 14, name: ""), "Miłego popołudnia")
        XCTAssertEqual(Greeting.text(hour: 20, name: " "), "Dobry wieczór")
        XCTAssertEqual(Greeting.text(hour: 2, name: "Ola"), "Pracujesz do późna, Ola")
        XCTAssertEqual(Greeting.tasksLine(dueCount: 4), "masz 4 zadania na dziś")
        XCTAssertEqual(Greeting.tasksLine(dueCount: 0), "na dziś wszystko zrobione ✨")
    }
}
