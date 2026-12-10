#if DEBUG
import Foundation
import SwiftData

/// Fictional companies for the promo screenshots. Lives only in an in-memory store – the real
/// database is never opened in promo mode. Debug builds only.
enum PromoDemoData {
    static func makeContainer(now: Date = .now, calendar: Calendar = .current) -> ModelContainer {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        DefaultContent.seedIfNeeded(in: context)
        Builder(context: context, now: now, calendar: calendar).build()
        try? context.save()
        return container
    }

    /// Text as copied from a Google Maps card – goes through the real parser on screenshot 3.
    static let mapsCardText = """
    Kwiaciarnia Pod Różą
    4,8
    (212)
    Kwiaciarnia · $$
    Otwarte ⋅ Zamknięcie: 19:00
    ul. 3 Maja 14, 35-030 Rzeszów
    +48 17 852 41 90
    https://maps.app.goo.gl/Pr0moDem0Kw1at
    """

    /// The calling window at „3 / 12”: two calls done, a note typed for the third.
    @MainActor
    static func callModel(for clients: [Client]) -> CallModeModel {
        let model = CallModeModel()
        model.start(with: clients)
        for outcome in [CallOutcome.noAnswer, .callBack] {
            guard let id = model.session?.current, let client = clients.first(where: { $0.id == id }) else { break }
            let token = CallUndoToken(clientID: id, snapshot: ClientCallSnapshot(client), createdActivityIDs: [])
            model.record(outcome, token: token, company: client.company)
        }
        model.toast = nil
        model.callNote = "Właściciel – pan Marco. Pyta o zamówienia online i menu na telefonie."
        return model
    }

    private struct Builder {
        let context: ModelContext
        let now: Date
        let calendar: Calendar

        private var today: Date { calendar.startOfDay(for: now) }

        private func day(_ offset: Int, hour: Int = 10, minute: Int = 0) -> Date {
            calendar.at(hour: hour, minute: minute, on: calendar.adding(days: offset, to: today))
        }

        @discardableResult
        private func client(
            _ company: String, person: String = "", phone: String, city: String = "Rzeszów", industry: String,
            website: String = "", address: String, stage: PipelineStage, value: Double = 3_500,
            notes: String = "", pitch: String = "", createdDaysAgo: Int = 20
        ) -> Client {
            let domain = String(company.lowercased().filter { $0.isLetter && $0.isASCII }.prefix(14))
            let client = Client(
                company: company, person: person, phone: phone,
                email: "kontakt@\(domain).pl",
                website: website, city: city, industry: industry, source: .googleMaps, stage: .new,
                value: value, notes: notes, createdAt: day(-createdDaysAgo, hour: 9), packageName: "Strona firmowa"
            )
            client.address = address
            client.salesPitch = pitch
            context.insert(client)
            context.add(Activity(type: .system, text: "Dodano z Map", date: client.createdAt), to: client)
            if stage != .new {
                ClientService(context: context, calendar: calendar, now: { day(-createdDaysAgo + 3, hour: 11) })
                    .changeStage(client, to: stage)
            }
            return client
        }

        private func note(_ client: Client, _ type: ActivityType, _ text: String, daysAgo: Int, hour: Int = 11) {
            context.add(Activity(type: type, text: text, date: day(-daysAgo, hour: hour, minute: 20)), to: client)
        }

        func build() {
            buildQueue()
            buildRealizations()
            buildCare()
            buildOthers()
        }

        /// 12 companies in today's calling queue.
        private func buildQueue() {
            let salon = client("Salon Fryzjerski Nożyczki", person: "Anna Wrona", phone: "+48 602 114 209", industry: "Fryzjer",
                               website: "nozyczki-salon.pl", address: "ul. Grunwaldzka 7, 35-068 Rzeszów", stage: .contacted)
            salon.callbackAt = day(0, hour: 9)
            salon.nextDate = today
            salon.nextAction = "Oddzwonić o 09:00"

            let auto = client("Auto-Serwis Kowal", person: "Tomasz Kowal", phone: "+48 17 853 22 11", industry: "Mechanik",
                              address: "ul. Przemysłowa 18, 35-105 Rzeszów", stage: .contacted)
            auto.callbackAt = day(0, hour: 9, minute: 30)
            auto.nextDate = today
            auto.nextAction = "Oddzwonić o 09:30"

            let pizza = client(
                "Pizzeria Bella Napoli", person: "Marco Rossi", phone: "+48 17 862 40 15", industry: "Pizzeria",
                website: "bellanapoli-rzeszow.pl", address: "ul. Słowackiego 12, 35-060 Rzeszów", stage: .contacted, value: 3_500,
                notes: "Strona z 2014 r. – nie działa na telefonie, menu w PDF. Dużo opinii w Google (4,7).",
                pitch: "Konkurencja obok (Trattoria Sole) przyjmuje zamówienia online. Pokazać przykład menu na telefonie.",
                createdDaysAgo: 9
            )
            note(pizza, .call, "Wynik: Nie odebrał · próba 1 · kolejna próba: piątek", daysAgo: 4, hour: 12)
            note(pizza, .call, "Wynik: Oddzwonić · termin: dziś, 10:00\nWłaściciel jest od 10.", daysAgo: 1, hour: 15)
            pizza.callbackAt = day(0, hour: 10)
            pizza.nextDate = today
            pizza.nextAction = "Oddzwonić o 10:00"

            let followUps: [(String, String, String, String, String, Int)] = [
                ("Piekarnia Złoty Kłos", "+48 605 330 118", "Piekarnia", "ul. Hetmańska 40, 35-045 Rzeszów", "zlotyklos.pl", -1),
                ("Gabinet Weterynaryjny Łapa", "+48 17 855 61 02", "Weterynarz", "al. Rejtana 25, 35-310 Rzeszów", "", 0),
                ("Studio Paznokci Glow", "+48 512 345 678", "Kosmetyczka", "ul. Kościuszki 3, 35-030 Rzeszów", "", -2),
                ("Hydraulik Nowak 24h", "+48 698 220 441", "Hydraulik", "ul. Lwowska 112, 35-301 Rzeszów", "hydraulik-nowak.pl", 0)
            ]
            for (index, item) in followUps.enumerated() {
                let lead = client(item.0, phone: item.1, industry: item.2, website: item.4, address: item.3,
                                  stage: index % 2 == 0 ? .contacted : .new, createdDaysAgo: 12 + index)
                lead.nextDate = calendar.adding(days: item.5, to: today)
                lead.nextAction = "Zadzwonić ponownie"
                lead.callAttempts = index % 2 == 0 ? 1 : 0
            }

            let fresh: [(String, String, String, String, String)] = [
                ("Kwiaty u Basi", "+48 663 404 771", "Kwiaciarnia", "ul. Matejki 5", "35-064"),
                ("Szkoła Jazdy Start", "+48 17 864 90 30", "Szkoła jazdy", "ul. Dąbrowskiego 66", "35-040"),
                ("Fizjoterapia Ruch", "+48 731 556 102", "Fizjoterapeuta", "ul. Krakowska 28", "35-111"),
                ("Kawiarnia Ziarno", "+48 794 118 650", "Kawiarnia", "ul. Mickiewicza 9", "35-064"),
                ("Ślusarz Mistrz Klucz", "+48 600 712 905", "Ślusarz", "ul. Podkarpacka 51", "35-082")
            ]
            for (index, item) in fresh.enumerated() {
                client(item.0, phone: item.1, industry: item.2, address: "\(item.3), \(item.4) Rzeszów",
                       stage: .new, createdDaysAgo: 3 + index)
            }
        }

        /// 4 websites being built.
        private func buildRealizations() {
            let projects: [(String, String, Double, ProjectPhase, Int, ProjectPaymentStatus)] = [
                ("Restauracja Pod Zamkiem", "Restauracja", 4_900, .approval, 2, .deposit),
                ("Biuro Rachunkowe Bilans", "Księgowość", 3_500, .design, 9, .deposit),
                ("Stomatologia Uśmiech", "Dentysta", 5_800, .deployment, -1, .paidInFull),
                ("Hotel Pod Lipami", "Hotel", 7_500, .brief, 21, .waiting)
            ]
            let engagements = EngagementService(context: context, calendar: calendar, now: { now })
            for (index, item) in projects.enumerated() {
                let project = client(item.0, phone: "+48 17 85\(index) 1\(index) 2\(index)", city: index == 3 ? "Łańcut" : "Rzeszów",
                                     industry: item.1, address: "ul. Rynek \(index + 2), 35-064 Rzeszów", stage: .negotiation,
                                     value: item.2, createdDaysAgo: 40 + index * 6)
                engagements.moveToRealization(project)
                engagements.setPhase(item.3, for: project)
                project.projectDeadline = calendar.adding(days: item.4, to: today)
                var tasks = project.projectTasks
                for taskIndex in tasks.indices where taskIndex < item.3.order + 1 { tasks[taskIndex].isDone = true }
                project.projectTasks = tasks
                engagements.setPaymentStatus(item.5, for: project)
            }
        }

        /// 5 websites in care with monthly fees.
        private func buildCare() {
            let care: [(String, String, String, Double, Int, Int, Int)] = [
                ("Kancelaria Adwokacka Lex", "Prawnik", "kancelaria-lex.pl", 199, 12, 40, 6),
                ("Fitness Klub Energia", "Siłownia", "energia-fitness.pl", 249, 75, 120, 3),
                ("Optyk Bystre Oko", "Optyk", "bystreoko.pl", 129, 30, 9, 14),
                ("Przedszkole Słoneczko", "Przedszkole", "slonecznko-rzeszow.pl", 99, 160, 210, 20),
                ("Warsztat Rowerowy Szprycha", "Serwis rowerów", "szprycha.pl", 149, 95, 64, 9)
            ]
            let engagements = EngagementService(context: context, calendar: calendar, now: { now })
            for (index, item) in care.enumerated() {
                let site = client(item.0, phone: "+48 50\(index) 2\(index)0 3\(index)\(index)", industry: item.1, website: item.2,
                                  address: "ul. Sienkiewicza \(10 + index), 35-002 Rzeszów", stage: .negotiation, value: 3_900,
                                  createdDaysAgo: 200 - index * 25)
                engagements.moveToRealization(site)
                engagements.setPaymentStatus(.paidInFull, for: site)
                engagements.moveToCare(site, monthlyFee: item.3, startDate: calendar.adding(days: -150 + index * 20, to: today))
                site.domainRenewal = calendar.adding(days: item.4, to: today)
                site.hostingRenewal = calendar.adding(days: item.5, to: today)
                site.lastCareUpdate = day(-item.6, hour: 14)
                site.careNotes = index == 0 ? "Aktualizacja zespołu i cennika porad. Kopia zapasowa co tydzień." : ""
            }
        }

        /// A few closed deals so the pipeline and the sidebar look lived-in.
        private func buildOthers() {
            client("Bar Mleczny Smak", phone: "+48 17 866 02 14", industry: "Bar", address: "ul. Szopena 3, 35-055 Rzeszów",
                   stage: .lost, createdDaysAgo: 30)
            let offer = client("Sklep Zoologiczny Azor", phone: "+48 17 867 33 90", industry: "Sklep zoologiczny",
                               address: "ul. Okulickiego 7, 35-206 Rzeszów", stage: .offer, value: 2_900, createdDaysAgo: 15)
            offer.nextDate = calendar.adding(days: 2, to: today)
            offer.nextAction = "Zadzwonić w sprawie oferty"
        }
    }
}
#endif
