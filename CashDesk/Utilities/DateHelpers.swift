import Foundation

extension Calendar {
    func adding(days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date
    }

    func adding(months: Int, to date: Date) -> Date {
        self.date(byAdding: .month, value: months, to: date) ?? date
    }

    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? startOfDay(for: date)
    }

    func isDate(_ date: Date, inSameMonthAs other: Date) -> Bool {
        isDate(date, equalTo: other, toGranularity: .month)
    }

    /// Whole days between the start of two days (positive when `to` is later).
    func daysBetween(_ from: Date, _ to: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: from), to: startOfDay(for: to)).day ?? 0
    }

    /// `date` moved to the given hour/minute of the same day.
    func at(hour: Int, minute: Int = 0, on date: Date) -> Date {
        self.date(bySettingHour: hour, minute: minute, second: 0, of: date) ?? date
    }
}
