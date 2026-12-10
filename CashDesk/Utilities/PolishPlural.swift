import Foundation

/// Polish plural forms: 1 klient, 2–4 klientów… (one / few / many).
enum PolishPlural {
    static func form(_ count: Int, one: String, few: String, many: String) -> String {
        let n = abs(count)
        if n == 1 { return one }
        let lastDigit = n % 10
        let lastTwo = n % 100
        if (2...4).contains(lastDigit) && !(12...14).contains(lastTwo) { return few }
        return many
    }

    static func days(_ count: Int) -> String { count == 1 ? "dzień" : "dni" }

    static func clients(_ count: Int) -> String {
        "\(count) " + form(count, one: "klient", few: "klientów", many: "klientów")
    }

    static func tasks(_ count: Int) -> String {
        "\(count) " + form(count, one: "zadanie", few: "zadania", many: "zadań")
    }

    static func followUps(_ count: Int) -> String {
        "\(count) " + form(count, one: "follow-up", few: "follow-upy", many: "follow-upów")
    }

    static func contacts(_ count: Int) -> String {
        form(count, one: "kontakt", few: "kontakty", many: "kontaktów")
    }

    static func payments(_ count: Int) -> String {
        "\(count) " + form(count, one: "płatność", few: "płatności", many: "płatności")
    }
}
