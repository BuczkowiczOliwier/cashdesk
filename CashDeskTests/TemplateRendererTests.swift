import XCTest
@testable import CashDesk

final class TemplateRendererTests: XCTestCase {
    private let full = TemplateContext(
        person: "Pani Anno", company: "Salon Nożyczki", website: "nozyczki.pl", city: "Przemyśl",
        packageName: "Wizytówka", price: "1 500 zł", myName: "Jan Kowalski"
    )

    func testAllVariablesAreReplaced() {
        let body = "Dzień dobry {osoba}! {firma} z {miasto}, strona {strona}: {pakiet} za {cena}. {moje_imie}"
        XCTAssertEqual(
            TemplateRenderer.render(body, with: full),
            "Dzień dobry Pani Anno! Salon Nożyczki z Przemyśl, strona nozyczki.pl: Wizytówka za 1 500 zł. Jan Kowalski"
        )
    }

    func testEmptyPersonRemovesPrecedingSpace() {
        var context = full
        context.person = ""
        XCTAssertEqual(TemplateRenderer.render("Dzień dobry {osoba},\nmiłego dnia", with: context), "Dzień dobry,\nmiłego dnia")
        XCTAssertEqual(TemplateRenderer.render("{osoba}, cześć", with: context), ", cześć")
    }

    func testEmptyWebsiteInParenthesesDisappears() {
        var context = full
        context.website = ""
        XCTAssertEqual(TemplateRenderer.render("obecnej strony ({strona}) widzę", with: context), "obecnej strony widzę")
    }

    func testUnknownTokensStayUntouched() {
        XCTAssertEqual(TemplateRenderer.render("{nieznana} {firma}", with: full), "{nieznana} Salon Nożyczki")
    }

    func testSubject() {
        XCTAssertEqual(TemplateRenderer.subject(for: full), "Strona internetowa dla Salon Nożyczki")
    }

    func testAppendingVariableAddsSpaceWhenNeeded() {
        XCTAssertEqual(TemplateRenderer.appending(.company, to: ""), "{firma}")
        XCTAssertEqual(TemplateRenderer.appending(.company, to: "Dla"), "Dla {firma}")
        XCTAssertEqual(TemplateRenderer.appending(.company, to: "Dla "), "Dla {firma}")
    }

    func testDefaultTemplatesRenderWithoutLeftoverTokens() {
        for template in DefaultContent.templates {
            let rendered = TemplateRenderer.render(template.body, with: full)
            XCTAssertFalse(rendered.contains("{"), "\(template.name) has an unknown token")
        }
        XCTAssertEqual(DefaultContent.templates.count, 5)
    }
}
