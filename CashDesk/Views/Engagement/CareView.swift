import SwiftData
import SwiftUI

/// OPIEKA – published websites looked after for a monthly fee.
struct CareView: View {
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    var body: some View {
        let care = EngagementService.careClients(clients)
        let summary = EngagementService.careSummary(clients)

        Group {
            if care.isEmpty {
                EmptyStateView(
                    title: "Nikt nie jest jeszcze w Opiece",
                    symbol: ClientEngagement.care.symbol,
                    message: "Po publikacji strony przenieś klienta do Opieki – zapiszesz abonament i przypomnienia o odnowieniu domeny i hostingu."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                        CareSummaryHeader(summary: summary)
                        LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                            ForEach(care) { client in
                                CareRow(client: client)
                            }
                        }
                    }
                    .padding(Theme.Spacing.l)
                }
            }
        }
        .navigationTitle("Opieka")
        .navigationSubtitle(PolishPlural.clients(care.count))
    }
}

private struct CareSummaryHeader: View {
    let summary: CareSummary

    var body: some View {
        // An adaptive grid – nothing measures the window (see ContentView).
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: Theme.Spacing.m, alignment: .top)], spacing: Theme.Spacing.m) {
            KPICard(
                title: "Klienci w opiece",
                value: "\(summary.clientCount)",
                symbol: ClientEngagement.care.symbol
            )
            KPICard(
                title: "Przychód miesięczny",
                value: Formatters.currency(summary.monthlyRevenue),
                symbol: "arrow.triangle.2.circlepath",
                caption: "rocznie \(Formatters.currency(summary.monthlyRevenue * 12))",
                highlight: true
            )
            UpcomingRenewalsCard(renewals: Array(summary.upcomingRenewals.prefix(3)))
        }
    }
}

private struct UpcomingRenewalsCard: View {
    let renewals: [CareRenewal]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Najbliższe odnowienia", systemImage: "calendar.badge.clock")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            if renewals.isEmpty {
                Text("Brak zaplanowanych odnowień")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
            ForEach(renewals) { renewal in
                HStack(spacing: 6) {
                    Image(systemName: renewal.kind.symbol)
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                    Text(renewal.company)
                        .font(.callout)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    DateBadge(date: renewal.date)
                }
                .help("\(renewal.kind.title): \(Formatters.longDate(renewal.date))")
            }
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .card()
    }
}

/// One client in care: website, fee, renewals, last update and notes.
private struct CareRow: View {
    @Bindable var client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var updateNote = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.s) {
                AvatarView(name: client.company, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Button {
                        appState.openClient(client.id)
                    } label: {
                        Text(client.company).font(.headline).lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .help("Otwórz kartę klienta")
                    websiteLink
                }
                .layoutPriority(1)
                Spacer(minLength: Theme.Spacing.xs)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(client.careMonthlyFee > 0 ? "\(Formatters.currency(client.careMonthlyFee)) / mies." : "Bez abonamentu")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(client.careMonthlyFee > 0 ? Theme.brandText : .secondary)
                    if let start = client.careStartDate {
                        Text("od \(Formatters.mediumDate(start))")
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Grid(alignment: .leading, horizontalSpacing: Theme.Spacing.s, verticalSpacing: 6) {
                GridRow {
                    label("Strona")
                    TextField("Adres strony", text: $client.publishedURL, prompt: Text("firma.pl"))
                        .textFieldStyle(.roundedBorder)
                    label("Abonament")
                    HStack(spacing: 4) {
                        TextField("0", value: $client.careMonthlyFee, format: .number.locale(Formatters.locale).precision(.fractionLength(0...2)))
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 80)
                        Text("zł / mies.").foregroundStyle(.secondary)
                    }
                }
                GridRow {
                    label("Domena")
                    renewalField("Odnowienie domeny", date: $client.domainRenewal)
                    label("Hosting")
                    renewalField("Odnowienie hostingu", date: $client.hostingRenewal)
                }
                GridRow {
                    label("Ostatnio")
                    Text(client.lastCareUpdate.map { Formatters.relativeDay($0) + " · " + Formatters.daysDistance($0) } ?? "Brak aktualizacji")
                        .font(.callout)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    label("Start")
                    OptionalDateField(title: "Start opieki", date: $client.careStartDate)
                }
            }

            HStack(spacing: Theme.Spacing.xs) {
                TextField("Co zrobione? np. aktualizacja cennika", text: $updateNote)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(saveUpdate)
                Button("Zapisz aktualizację", action: saveUpdate)
                    .buttonStyle(.brandSoft)
                    .help("Zapisuje datę ostatniej aktualizacji i wpis w historii klienta")
            }

            NotesEditor(text: $client.careNotes, placeholder: "Notatki „co zrobione” – zakres opieki, dostępy, ustalenia")
                .frame(maxHeight: 110)
        }
        .padding(Theme.Spacing.m)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.cardBorder, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        .contextMenu { ClientActionsMenu(client: client) }
        .onChange(of: client.careNotes) { client.touchIfStale() }
        .onChange(of: client.careMonthlyFee) { client.touchIfStale() }
    }

    @ViewBuilder
    private var websiteLink: some View {
        if let url = SystemActions.websiteURL(client.publishedURL) {
            Link(destination: url) {
                Label(client.publishedURL, systemImage: "globe")
                    .font(.caption)
                    .lineLimit(1)
            }
            .help("Otwórz \(client.publishedURL)")
        } else {
            Text("Brak adresu strony")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func renewalField(_ title: String, date: Binding<Date?>) -> some View {
        HStack(spacing: 4) {
            OptionalDateField(title: title, date: date, defaultOffsetDays: 365)
            if let value = date.wrappedValue,
               (0...EngagementService.renewalReminderDays).contains(Calendar.current.daysBetween(.now, value)) {
                Image(systemName: "bell.badge.fill")
                    .foregroundStyle(Theme.today)
                    .help("Odnowienie za mniej niż \(EngagementService.renewalReminderDays) dni")
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .gridColumnAlignment(.trailing)
    }

    private func saveUpdate() {
        withAnimation(Theme.snappy) {
            EngagementService(context: context).recordCareUpdate(client, note: updateNote)
        }
        updateNote = ""
    }
}

/// „Przenieś do Opieki” – monthly fee and start date, both optional („Pomiń”).
struct CareMoveSheet: View {
    let client: Client
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @State private var fee: Double = 0
    @State private var startDate = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: ClientEngagement.care.symbol)
                    .font(.title)
                    .foregroundStyle(ClientEngagement.care.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Przenieś do Opieki")
                        .font(.title3.weight(.semibold))
                    Text(client.company)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Form {
                LabeledContent("Abonament miesięczny") {
                    HStack(spacing: 4) {
                        TextField("Abonament", value: $fee, format: .number.locale(Formatters.locale).precision(.fractionLength(0...2)))
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .frame(width: 100)
                        Text("zł").foregroundStyle(.secondary)
                    }
                }
                DatePicker("Start opieki", selection: $startDate, displayedComponents: .date)
                    .environment(\.locale, Formatters.locale)
            }
            .formStyle(.columns)

            Text("Możesz to pominąć i uzupełnić później w zakładce Opieka.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Button("Anuluj") {
                    appState.careMoveRequest = nil
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Pomiń") { confirm(fee: nil, start: nil) }
                Button("Przenieś do Opieki") { confirm(fee: fee, start: startDate) }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 420)
        .onAppear {
            fee = client.careMonthlyFee
            startDate = client.careStartDate ?? .now
        }
    }

    private func confirm(fee: Double?, start: Date?) {
        withAnimation(Theme.snappy) {
            appState.confirmCareMove(client, monthlyFee: fee, startDate: start, context: context)
        }
        dismiss()
    }
}

#Preview {
    CareView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 900, height: 800)
}
