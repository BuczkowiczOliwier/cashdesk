import Foundation

/// Clients → CSV that opens correctly in Excel and Numbers (semicolon, UTF-8 with BOM, CRLF).
enum CSVExporter {
    static let separator = ";"
    static let byteOrderMark = "\u{FEFF}"

    static let headers = [
        "Firma", "Osoba", "Telefon", "E-mail", "Strona", "Miasto", "Branża", "Źródło", "Etap",
        "Pakiet", "Wartość (zł)", "Następny krok", "Termin", "Dodano", "Ostatnia zmiana", "Powód przegranej", "Notatki"
    ]

    static func csv(for clients: [Client], calendar: Calendar = .current) -> String {
        let rows = clients.sorted { $0.company.localizedStandardCompare($1.company) == .orderedAscending }.map { client in
            [
                client.company, client.person, client.phone, client.email, client.website, client.city,
                client.industry, client.source.title, client.stage.title, client.packageName ?? "",
                Formatters.plainNumber(client.value), client.nextAction,
                client.nextDate.map { isoDay($0, calendar: calendar) } ?? "",
                isoDay(client.createdAt, calendar: calendar), isoDay(client.updatedAt, calendar: calendar),
                client.lostReason?.title ?? "", client.notes
            ]
        }
        let lines = ([headers] + rows).map { $0.map(escape).joined(separator: separator) }
        return byteOrderMark + lines.joined(separator: "\r\n") + "\r\n"
    }

    static func data(for clients: [Client]) -> Data {
        Data(csv(for: clients).utf8)
    }

    static func escape(_ field: String) -> String {
        let needsQuotes = field.contains(separator) || field.contains("\"") || field.contains("\n") || field.contains("\r")
        guard needsQuotes else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func isoDay(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
