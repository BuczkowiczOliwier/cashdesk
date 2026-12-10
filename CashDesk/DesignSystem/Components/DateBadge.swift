import SwiftUI

/// Next-step date with status colour: red when overdue, orange for today.
struct DateBadge: View {
    let date: Date
    var now: Date = .now

    private var status: TodoItem.Bucket? {
        let days = Calendar.current.daysBetween(now, date)
        if days < 0 { return .overdue }
        if days == 0 { return .today }
        return nil
    }

    var body: some View {
        let tint = status?.color ?? Theme.upcoming
        TintedBadge(
            text: Formatters.relativeDay(date, now: now),
            symbol: status == .overdue ? "exclamationmark.circle.fill" : "calendar",
            tint: tint
        )
        .help(Formatters.longDate(date).capitalizedFirstLetter + " · " + Formatters.daysDistance(date, now: now))
        .accessibilityLabel("Termin: \(Formatters.relativeDay(date, now: now))\(status == .overdue ? ", zaległe" : "")")
    }
}

#Preview {
    VStack {
        DateBadge(date: .now.addingTimeInterval(-86_400 * 2))
        DateBadge(date: .now)
        DateBadge(date: .now.addingTimeInterval(86_400 * 3))
    }
    .padding()
}
