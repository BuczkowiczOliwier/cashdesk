import Foundation

/// Single source of Polish formatting (currency, dates, percentages).
enum Formatters {
    static let locale = Locale(identifier: "pl_PL")

    /// Built once – creating a Calendar is expensive and dates are formatted in every list row.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        calendar.firstWeekday = 2
        return calendar
    }()

    // MARK: Currency

    /// „12 500 zł” – whole złoty, Polish grouping.
    static func currency(_ amount: Double) -> String {
        amount.formatted(
            .currency(code: "PLN")
            .locale(locale)
            .precision(.fractionLength(0))
        )
    }

    /// „12,5 tys. zł” – for tight spaces such as chart axes.
    static func compactCurrency(_ amount: Double) -> String {
        if abs(amount) >= 1_000 {
            let thousands = (amount / 1_000).formatted(.number.locale(locale).precision(.fractionLength(0...1)))
            return "\(thousands) tys. zł"
        }
        return currency(amount)
    }

    /// Plain number for editing / CSV („3500” or „3500,5”).
    static func plainNumber(_ amount: Double) -> String {
        amount.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
    }

    // MARK: Percent

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.locale(locale).precision(.fractionLength(0)))
    }

    /// „+12%” / „−8%”.
    static func signedPercent(_ fraction: Double) -> String {
        let value = percent(abs(fraction))
        if fraction > 0.0005 { return "+\(value)" }
        if fraction < -0.0005 { return "−\(value)" }
        return value
    }

    // MARK: Dates

    /// „niedziela, 1 listopada”.
    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).weekday(.wide).day().month(.wide))
    }

    /// „12 lis 2026”.
    static func mediumDate(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.abbreviated).year())
    }

    /// „12 lis”.
    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).day().month(.abbreviated))
    }

    /// „14:05”. Services pass their calendar's time zone so the text matches their date maths.
    static func time(_ date: Date, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle.dateTime.locale(locale).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// „listopad 2026”.
    static func monthLong(_ date: Date) -> String {
        date.formatted(.dateTime.locale(locale).month(.wide).year()).capitalizedFirstLetter
    }

    /// Relative day: „Dziś”, „Jutro”, „Wczoraj”, a weekday within the next week („wtorek”),
    /// otherwise „12 lis” (with the year when it differs from the current one).
    static func relativeDay(_ date: Date, now: Date = .now, calendar: Calendar = Formatters.calendar) -> String {
        let start = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: date)
        let diff = calendar.dateComponents([.day], from: start, to: day).day ?? 0
        switch diff {
        case 0: return "Dziś"
        case 1: return "Jutro"
        case -1: return "Wczoraj"
        case 2...6: return date.formatted(.dateTime.locale(locale).weekday(.wide))
        default:
            if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
                return mediumDate(date)
            }
            return shortDate(date)
        }
    }

    /// „Dziś, 14:05” / „wtorek, 9:30” / „12 lis, 9:30”.
    static func relativeDateTime(_ date: Date, now: Date = .now) -> String {
        "\(relativeDay(date, now: now)), \(time(date))"
    }

    /// „2 dni temu”, „za 3 dni” – short distance for tooltips.
    static func daysDistance(_ date: Date, now: Date = .now, calendar: Calendar = Formatters.calendar) -> String {
        let diff = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if diff == 0 { return "dziś" }
        let count = abs(diff)
        let noun = PolishPlural.days(count)
        return diff > 0 ? "za \(count) \(noun)" : "\(count) \(noun) temu"
    }
}

extension String {
    var capitalizedFirstLetter: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }

    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
