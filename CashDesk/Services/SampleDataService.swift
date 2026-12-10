import Foundation
import SwiftData

/// Realistic demo data: fictional businesses from Podkarpacie in every stage,
/// with history, payments spread over 12 months and activity from the last 14 days.
struct SampleDataService {
    let context: ModelContext
    var calendar: Calendar = .current
    var now: Date = .now

    private struct Seed {
        var company: String
        var person: String
        var city: String
        var industry: String
        var source: LeadSource
        var stage: PipelineStage
        var packageName: String?
        var value: Double
        var createdDaysAgo: Int
        /// For lost clients: the furthest stage reached before losing.
        var reachedBeforeLoss: PipelineStage = .contacted
        var lostReason: LostReason?
        var wonDaysAgo: Int?
        /// (label, share of value, due offset, paid days ago or nil)
        var payments: [(String, Double, Int, Int?)] = []
        var nextAction = ""
        var nextInDays: Int?
        var website = ""
        var notes = ""
    }

    private var seeds: [Seed] {
        [
            Seed(company: "Piekarnia „Pod Kłosem”", person: "Jan Wójcik", city: "Rzeszów", industry: "Piekarnia",
                 source: .googleMaps, stage: .done, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 340,
                 wonDaysAgo: 318, payments: [("Zaliczka 50%", 0.5, -318, 317), ("Płatność końcowa", 0.5, -297, 295)],
                 nextAction: "Poprosić o opinię w Google", nextInDays: 2, website: "podklosem.pl",
                 notes: "Stara strona z 2012 r., brak wersji mobilnej. Chcą pokazać ofertę tortów okolicznościowych."),
            Seed(company: "Auto-Serwis Kowalczyk", person: "Marek Kowalczyk", city: "Krosno", industry: "Warsztat samochodowy",
                 source: .referral, stage: .done, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 290,
                 wonDaysAgo: 262, payments: [("Zaliczka 50%", 0.5, -262, 261), ("Płatność końcowa", 0.5, -241, 236)],
                 notes: "Polecenie od piekarni. Klienci szukają godzin otwarcia i cennika wymiany opon."),
            Seed(company: "Salon Fryzjerski „Nożyczki”", person: "Anna Nowak", city: "Przemyśl", industry: "Fryzjer",
                 source: .instagram, stage: .done, packageName: "Wizytówka", value: 1_500, createdDaysAgo: 220,
                 wonDaysAgo: 201, payments: [("Zaliczka 50%", 0.5, -201, 200), ("Płatność końcowa", 0.5, -180, 178)],
                 website: "", notes: "Tylko profil na Instagramie. Chcą rezerwacji online."),
            Seed(company: "Kancelaria Radcy Prawnego Katarzyna Mazur", person: "Katarzyna Mazur", city: "Rzeszów", industry: "Kancelaria",
                 source: .coldEmail, stage: .done, packageName: "Strona firmowa", value: 4_200, createdDaysAgo: 175,
                 wonDaysAgo: 150, payments: [("Zaliczka 50%", 0.5, -150, 149), ("Płatność końcowa", 0.5, -129, 120)],
                 nextAction: "Zapytać o polecenie", nextInDays: 6, website: "mazur-kancelaria.pl",
                 notes: "Strona na darmowym kreatorze, reklamy na górze. Zależy im na powadze i RODO."),
            Seed(company: "Gabinet Stomatologiczny „Uśmiech”", person: "Ewa Zielińska", city: "Mielec", industry: "Stomatolog",
                 source: .googleMaps, stage: .done, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 110,
                 wonDaysAgo: 88, payments: [("Zaliczka 50%", 0.5, -88, 87), ("Płatność końcowa", 0.5, -67, 62), ("Opieka techniczna (rok)", 0.17, -40, 38)],
                 website: "usmiech-mielec.pl", notes: "Brak cennika i zdjęć gabinetu. Konkurencja ma rezerwacje online."),
            Seed(company: "Hotel „Bieszczadzki Zakątek”", person: "Tomasz Pawlak", city: "Ustrzyki Dolne", industry: "Hotel",
                 source: .phone, stage: .inProgress, packageName: "Sklep internetowy", value: 7_500, createdDaysAgo: 64,
                 wonDaysAgo: 24, payments: [("Zaliczka 50%", 0.5, -24, 23), ("Płatność końcowa", 0.5, 3, nil)],
                 nextAction: "Wysłać projekt strony głównej", nextInDays: 0, website: "bieszczadzki-zakatek.pl",
                 notes: "Rezerwacje tylko przez Booking (prowizja 15%). Chcą własny system rezerwacji."),
            Seed(company: "Restauracja „Galicyjska”", person: "Piotr Duda", city: "Jarosław", industry: "Restauracja",
                 source: .facebook, stage: .inProgress, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 58,
                 wonDaysAgo: 33, payments: [("Zaliczka 50%", 0.5, -33, 32), ("Płatność końcowa", 0.5, -5, nil)],
                 nextAction: "Przypomnieć o płatności końcowej", nextInDays: -1,
                 notes: "Menu w PDF, nieczytelne na telefonie. Chcą zamówień na wynos."),
            Seed(company: "Studio Urody „Bella”", person: "Karolina Lewandowska", city: "Rzeszów", industry: "Kosmetyczka",
                 source: .instagram, stage: .done, packageName: "Wizytówka", value: 1_500, createdDaysAgo: 40,
                 wonDaysAgo: 30, payments: [("Zaliczka 50%", 0.5, -30, 29), ("Płatność końcowa", 0.5, -9, 0)],
                 nextAction: "Poprosić o opinię w Google", nextInDays: 3),
            Seed(company: "Kwiaciarnia „Różany Ogród”", person: "Magdalena Kaczmarek", city: "Dębica", industry: "Kwiaciarnia",
                 source: .instagram, stage: .negotiation, packageName: "Sklep internetowy", value: 7_500, createdDaysAgo: 26,
                 nextAction: "Wysłać poprawioną ofertę", nextInDays: 0,
                 notes: "Chcą sprzedawać bukiety online z dostawą w Dębicy. Negocjują cenę – rozważyć raty."),
            Seed(company: "Stolarnia „Drewno-Art”", person: "Krzysztof Lis", city: "Sanok", industry: "Stolarnia",
                 source: .referral, stage: .offer, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 19,
                 nextAction: "Zadzwonić w sprawie oferty", nextInDays: -2,
                 notes: "Piękne realizacje, ale brak portfolio w sieci. Argument: galeria realizacji."),
            Seed(company: "Biuro Rachunkowe „Bilans”", person: "Agnieszka Król", city: "Rzeszów", industry: "Biuro rachunkowe",
                 source: .coldEmail, stage: .offer, packageName: "Wizytówka", value: 1_500, createdDaysAgo: 15,
                 nextAction: "Zadzwonić w sprawie oferty", nextInDays: 0, website: "bilans-rzeszow.pl",
                 notes: "Strona nie ma certyfikatu SSL – przeglądarka pokazuje „Niezabezpieczona”."),
            Seed(company: "Szkoła Językowa „Lingua”", person: "Michał Wróbel", city: "Łańcut", industry: "Szkoła językowa",
                 source: .facebook, stage: .contacted, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 12,
                 nextAction: "Wysłać ofertę", nextInDays: 3,
                 notes: "Zapisy przez telefon. Chcą formularza zapisów i grafiku zajęć."),
            Seed(company: "Przychodnia Weterynaryjna „Łapa”", person: "Joanna Wieczorek", city: "Tarnobrzeg", industry: "Weterynarz",
                 source: .googleMaps, stage: .contacted, value: 3_500, createdDaysAgo: 9,
                 nextAction: "Follow-up", nextInDays: -1, website: "lapa-vet.pl",
                 notes: "Strona ładuje się 9 s. Brak godzin dyżurów."),
            Seed(company: "Pensjonat „Pod Tarnicą”", person: "Grzegorz Jabłoński", city: "Wetlina", industry: "Pensjonat",
                 source: .googleMaps, stage: .new, value: 3_500, createdDaysAgo: 4,
                 nextAction: "Pierwszy kontakt", nextInDays: 0,
                 notes: "Brak strony, tylko wizytówka Google z 4,8★."),
            Seed(company: "Studio Fitness „Forma”", person: "Paulina Majewska", city: "Rzeszów", industry: "Siłownia",
                 source: .instagram, stage: .new, value: 3_500, createdDaysAgo: 2,
                 nextAction: "Pierwszy kontakt", nextInDays: 1),
            Seed(company: "Firma Budowlana „Bud-Mar”", person: "", city: "Strzyżów", industry: "Budownictwo",
                 source: .phone, stage: .new, value: 0, createdDaysAgo: 1,
                 nextAction: "Pierwszy kontakt", nextInDays: 5),
            Seed(company: "Pizzeria „Da Mario”", person: "Mariusz Górski", city: "Rzeszów", industry: "Pizzeria",
                 source: .facebook, stage: .lost, packageName: "Strona firmowa", value: 3_500, createdDaysAgo: 130,
                 reachedBeforeLoss: .negotiation, lostReason: .tooExpensive),
            Seed(company: "Sklep Rowerowy „Szprycha”", person: "Łukasz Pietrzak", city: "Krosno", industry: "Sklep rowerowy",
                 source: .coldEmail, stage: .lost, packageName: "Sklep internetowy", value: 7_500, createdDaysAgo: 80,
                 reachedBeforeLoss: .offer, lostReason: .competitor),
            Seed(company: "Gabinet Masażu „Relaks”", person: "Natalia Sikora", city: "Mielec", industry: "Masaż",
                 source: .googleMaps, stage: .lost, value: 1_500, createdDaysAgo: 45,
                 reachedBeforeLoss: .contacted, lostReason: .noResponse)
        ]
    }

    // MARK: Building

    private func day(_ offset: Int, hour: Int = 10, minute: Int = 0) -> Date {
        calendar.at(hour: hour, minute: minute, on: calendar.adding(days: offset, to: now))
    }

    @discardableResult
    func load() -> [Client] {
        let clients = seeds.map(makeClient)
        addRecentActivity(to: clients)
        addEngagements(to: clients)
        return clients
    }

    /// Won deals go to Realizacje (with phases, deadlines and a checklist), finished ones with
    /// a website to Opieka (monthly fee and renewals) – so both views have something to show.
    private func addEngagements(to clients: [Client]) {
        let phases: [ProjectPhase] = [.design, .approval, .brief, .deployment]
        let deadlines = [2, 12, -1, 6]
        for (index, client) in clients.filter({ $0.stage == .inProgress }).enumerated() {
            client.engagement = .realization
            client.projectPhase = phases[index % phases.count]
            client.projectDeadline = calendar.startOfDay(for: day(deadlines[index % deadlines.count]))
            var tasks = EngagementService.defaultTasks.map { ProjectTask(title: $0) }
            for taskIndex in tasks.indices where taskIndex <= client.projectPhase.order { tasks[taskIndex].isDone = true }
            client.projectTasks = tasks
        }
        let fees: [Double] = [150, 99, 199, 120]
        for (index, client) in clients.filter({ $0.stage == .done }).prefix(4).enumerated() {
            client.engagement = .care
            client.projectPhase = .published
            client.careMonthlyFee = fees[index % fees.count]
            client.careStartDate = calendar.startOfDay(for: client.closedAt ?? day(-60))
            client.publishedURL = client.website.isEmpty ? "" : client.website
            client.domainRenewal = calendar.startOfDay(for: day(10 + 45 * index))
            client.hostingRenewal = calendar.startOfDay(for: day(25 + 60 * index))
            client.lastCareUpdate = day(-7 - 9 * index)
            client.careNotes = index == 0 ? "Aktualizacja cennika i zdjęć w galerii." : ""
        }
    }

    private func makeClient(from seed: Seed) -> Client {
        let created = day(-seed.createdDaysAgo, hour: 9)
        let client = Client(
            company: seed.company, person: seed.person, phone: phoneNumber(for: seed.company),
            email: email(for: seed), website: seed.website, city: seed.city, industry: seed.industry,
            source: seed.source, stage: .new, value: seed.value, notes: seed.notes,
            nextAction: seed.nextAction, nextDate: seed.nextInDays.map { calendar.startOfDay(for: day($0)) },
            createdAt: created, packageName: seed.packageName
        )
        context.insert(client)
        context.add(Activity(type: .system, text: "Dodano klienta", date: created), to: client)

        let path = stagePath(for: seed)
        let span = max(1, (seed.wonDaysAgo.map { seed.createdDaysAgo - $0 } ?? seed.createdDaysAgo) - 1)
        var previous = PipelineStage.new
        for (index, stage) in path.enumerated() {
            let offset: Int
            if stage.isWon, let won = seed.wonDaysAgo {
                offset = stage == .done ? -max(0, won - 25) : -won
            } else {
                offset = -seed.createdDaysAgo + span * (index + 1) / (path.count + 1)
            }
            let date = day(min(offset, 0), hour: 11 + index % 5, minute: 15 * (index % 4))
            addHistory(for: stage, to: client, at: date)
            var text = "Etap: \(previous.title) → \(stage.title)"
            if stage == .lost, let reason = seed.lostReason { text += " · powód: \(reason.title)" }
            context.add(Activity(type: .system, text: text, date: date.addingTimeInterval(60)), to: client)
            client.markReached(stage)
            previous = stage
            if stage.isWon && client.wonAt == nil { client.wonAt = date }
            if stage == .done || stage == .lost { client.closedAt = date }
        }
        client.stage = seed.stage
        client.lostReason = seed.lostReason
        if let won = seed.wonDaysAgo { client.wonAt = day(-won) }

        for (label, share, dueOffset, paidAgo) in seed.payments {
            let payment = Payment(
                label: label, amount: (seed.value * share).rounded(), dueDate: calendar.startOfDay(for: day(dueOffset)),
                isPaid: paidAgo != nil, paidAt: paidAgo.map { day(-$0, hour: 12) }
            )
            context.add(payment, to: client)
            if let paidAt = payment.paidAt {
                context.add(Activity(type: .system, text: "Wpłata: \(Formatters.currency(payment.amount)) (\(label))", date: paidAt), to: client)
            }
        }
        client.updatedAt = client.activities.map(\.date).max() ?? created
        return client
    }

    private func stagePath(for seed: Seed) -> [PipelineStage] {
        if seed.stage == .lost {
            return PipelineStage.funnel.filter { $0 != .new && $0.order <= seed.reachedBeforeLoss.order } + [.lost]
        }
        return PipelineStage.funnel.filter { $0 != .new && $0.order <= seed.stage.order }
    }

    /// A human entry that explains each stage transition.
    private func addHistory(for stage: PipelineStage, to client: Client, at date: Date) {
        let entry: (ActivityType, String)? = switch stage {
        case .contacted: (.call, "Pierwsza rozmowa – zainteresowani nową stroną, prośba o więcej informacji.")
        case .offer: (.offer, "Wysłano ofertę: \(client.packageName ?? "strona internetowa"), \(Formatters.currency(client.value)).")
        case .negotiation: (.meeting, "Spotkanie w firmie – omówienie zakresu i ceny.")
        case .inProgress: (.email, "Akceptacja oferty, start projektu.")
        case .done: (.note, "Strona oddana i opublikowana.")
        case .new, .lost: nil
        }
        if let entry {
            context.add(Activity(type: entry.0, text: entry.1, date: date), to: client)
        }
    }

    /// Contacts from the last 14 days so the activity chart and the daily goal look alive.
    private func addRecentActivity(to clients: [Client]) {
        let open = clients.filter { $0.stage.isActive }
        guard !open.isEmpty else { return }
        let perDay = [4, 7, 0, 5, 9, 3, 6, 8, 2, 0, 7, 10, 5, 6]   // oldest → today
        let kinds: [(ActivityType, String)] = [
            (.call, "Rozmowa telefoniczna – omówienie potrzeb."),
            (.email, "Wysłano e-mail z przykładowymi realizacjami."),
            (.call, "Nie odebrał(a), oddzwonić."),
            (.meeting, "Krótkie spotkanie, przedstawienie portfolio."),
            (.email, "Odpowiedź na pytania o hosting i domenę.")
        ]
        var seed = 7
        for (index, count) in perDay.enumerated() {
            let offset = index - (perDay.count - 1)
            for slot in 0..<count {
                seed = (seed * 31 + 17) % 997
                let client = open[seed % open.count]
                let kind = kinds[(seed / 7) % kinds.count]
                let date = day(offset, hour: 8 + (slot % 9), minute: (seed % 4) * 15)
                guard date <= now else { continue }
                context.add(Activity(type: kind.0, text: kind.1, date: date), to: client)
            }
        }
    }

    // MARK: Contact details

    private func phoneNumber(for company: String) -> String {
        let digits = company.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) % 1_000_000 }
        return String(format: "+48 6%02d %03d %03d", digits % 100, (digits / 100) % 1_000, (digits / 7) % 1_000)
    }

    private func email(for seed: Seed) -> String {
        let domain = seed.website.isEmpty ? "poczta.fm" : seed.website
        let name = seed.person.split(separator: " ").first.map(String.init)?.folding(options: .diacriticInsensitive, locale: Formatters.locale).lowercased().replacingOccurrences(of: "ł", with: "l")
        return "\(name ?? "biuro")@\(domain)"
    }
}
