import Foundation
import SwiftData
@testable import CashDesk

/// An isolated in-memory store. Keep the struct alive for the whole test – the context needs its container.
struct TestStore {
    let container: ModelContainer
    let context: ModelContext

    init() {
        container = ModelContainerFactory.makeInMemoryContainer()
        context = ModelContext(container)
    }
}

enum TestDates {
    static var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Warsaw") ?? .current
        calendar.locale = Locale(identifier: "pl_PL")
        return calendar
    }()

    /// Sunday, 15 November 2026, 12:00 Warsaw time.
    static let now: Date = date(2026, 11, 15, hour: 12)

    static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    static func days(_ offset: Int, hour: Int = 10) -> Date {
        calendar.at(hour: hour, on: calendar.adding(days: offset, to: now))
    }
}

extension TestStore {
    func clientService() -> ClientService {
        ClientService(context: context, calendar: TestDates.calendar, now: { TestDates.now })
    }

    func paymentService() -> PaymentService {
        PaymentService(context: context, calendar: TestDates.calendar, now: { TestDates.now })
    }

    @discardableResult
    func makeClient(
        _ company: String = "Piekarnia",
        stage: PipelineStage = .new,
        value: Double = 3_000,
        source: LeadSource = .googleMaps,
        nextDate: Date? = nil
    ) -> Client {
        let client = Client(company: company, source: source, stage: stage, value: value, nextDate: nextDate, createdAt: TestDates.days(-30))
        context.insert(client)
        return client
    }

    @discardableResult
    func addPayment(to client: Client, amount: Double, due: Date, paidAt: Date? = nil) -> Payment {
        context.add(Payment(label: "Rata", amount: amount, dueDate: due, isPaid: paidAt != nil, paidAt: paidAt), to: client)
    }
}

extension String {
    /// ICU uses non-breaking spaces in Polish formatting; tests compare with plain spaces.
    var normalizedSpaces: String {
        replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    }
}
