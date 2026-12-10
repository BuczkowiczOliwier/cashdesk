import Foundation

/// Placeholders available in message templates.
enum TemplateVariable: String, CaseIterable, Identifiable {
    case person = "osoba"
    case company = "firma"
    case website = "strona"
    case city = "miasto"
    case package = "pakiet"
    case price = "cena"
    case myName = "moje_imie"

    var id: String { rawValue }
    var token: String { "{\(rawValue)}" }

    var title: String {
        switch self {
        case .person: "Osoba"
        case .company: "Firma"
        case .website: "Strona"
        case .city: "Miasto"
        case .package: "Pakiet"
        case .price: "Cena"
        case .myName: "Moje imię"
        }
    }
}

/// Values substituted into a template.
struct TemplateContext: Equatable {
    var person = ""
    var company = ""
    var website = ""
    var city = ""
    var packageName = ""
    var price = ""
    var myName = ""

    init(person: String = "", company: String = "", website: String = "", city: String = "",
         packageName: String = "", price: String = "", myName: String = "") {
        self.person = person
        self.company = company
        self.website = website
        self.city = city
        self.packageName = packageName
        self.price = price
        self.myName = myName
    }

    init(client: Client, myName: String) {
        self.init(
            person: client.person.trimmed,
            company: client.company.trimmed,
            website: client.website.trimmed,
            city: client.city.trimmed,
            packageName: client.packageName ?? "",
            price: client.value > 0 ? Formatters.currency(client.value) : "",
            myName: myName.trimmed
        )
    }

    func value(for variable: TemplateVariable) -> String {
        switch variable {
        case .person: person
        case .company: company
        case .website: website
        case .city: city
        case .package: packageName
        case .price: price
        case .myName: myName
        }
    }
}

/// Replaces `{placeholders}` in a template body.
enum TemplateRenderer {
    static let subjectTemplate = "Strona internetowa dla {firma}"

    /// Alternative spellings accepted in templates: `{nazwa_firmy}` = `{firma}`, `{imie}` = `{osoba}`.
    static let aliases: [String: TemplateVariable] = ["nazwa_firmy": .company, "imie": .person, "imię": .person]

    static func render(_ template: String, with context: TemplateContext) -> String {
        var result = template
        for (alias, variable) in aliases {
            result = result.replacingOccurrences(of: "{\(alias)}", with: variable.token)
        }
        // „Dzień dobry {osoba},” → „Dzień dobry,” when the person is unknown.
        if context.person.isEmpty {
            result = result.replacing(#/[ \t]+\{osoba\}/#, with: "")
        }
        for variable in TemplateVariable.allCases {
            result = result.replacingOccurrences(of: variable.token, with: context.value(for: variable))
        }
        // „obecnej strony ({strona})” with no website → „obecnej strony”.
        return result.replacingOccurrences(of: " ()", with: "")
    }

    static func subject(for context: TemplateContext) -> String {
        render(subjectTemplate, with: context)
    }

    /// Inserts a token at the end of the text, adding a separating space when needed.
    static func appending(_ variable: TemplateVariable, to text: String) -> String {
        guard let last = text.last else { return variable.token }
        return last.isWhitespace ? text + variable.token : text + " " + variable.token
    }
}
