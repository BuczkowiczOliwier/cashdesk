import SwiftData
import SwiftUI

/// Preview of a company pasted from Google Maps / Apple Maps (⌘V). Enter adds the client.
struct MapsImportSheet: View {
    let card: MapsCard
    /// Debug promo generator: no online lookup.
    var looksUpOnline = true

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    @State private var draft = MapsCard()
    @State private var isLookingUp = false
    @State private var didLoad = false
    @State private var didSave = false

    var body: some View {
        let duplicates = DuplicateDetector.duplicates(name: draft.name, phone: draft.phone, in: clients)
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "map.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.brandText)
                    .frame(width: 40, height: 40)
                    .background(Theme.brandSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Nowy klient z Map")
                        .font(.title3.weight(.semibold))
                    Text(subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isLookingUp {
                    ProgressView()
                        .controlSize(.small)
                    Text("Szukam danych…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Form {
                field("Nazwa", text: $draft.name, prompt: "Nazwa firmy (wymagana)", symbol: "building.2", recognized: !card.name.isEmpty)
                field("Adres", text: $draft.address, prompt: "ul. Długa 5, 35-001 Rzeszów", symbol: "mappin.and.ellipse", recognized: !card.address.isEmpty)
                field("Miasto", text: $draft.city, prompt: "Rzeszów", symbol: "building.columns", recognized: !card.city.isEmpty)
                field("Telefon", text: $draft.phone, prompt: "+48 600 000 000", symbol: "phone", recognized: !card.phone.isEmpty)
                field("Strona", text: $draft.website, prompt: "Brak strony – świetny powód do telefonu", symbol: "safari", recognized: !card.website.isEmpty)
                field("Branża", text: $draft.industry, prompt: "np. Pizzeria", symbol: "tag", recognized: !card.industry.isEmpty)
                field("Mapa", text: $draft.mapsURL, prompt: "Link do mapy", symbol: "map", recognized: !card.mapsURL.isEmpty)
            }
            .formStyle(.columns)

            if !duplicates.isEmpty {
                DuplicateWarning(clients: duplicates) { client in
                    dismiss()
                    appState.select(.clients)
                    appState.openClient(client.id)
                }
            }

            HStack {
                Text("Status „Do kontaktu” · ⏎ dodaje · Esc zamyka")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Anuluj") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(duplicates.isEmpty ? "Dodaj klienta" : "Dodaj mimo to") { save() }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
                    .disabled(draft.name.trimmed.isEmpty)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 520)
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            draft = card
        }
        .task {
            await lookUpIfNeeded()
        }
    }

    private var subtitle: String {
        if card.needsLookup { return "Z linku do mapy – sprawdź i uzupełnij dane" }
        return "Rozpoznane dane – popraw, jeśli trzeba"
    }

    /// A bare map link (or a link with a name only): ask Maps for the rest.
    private func lookUpIfNeeded() async {
        guard looksUpOnline, !card.mapsURL.isEmpty, card.phone.isEmpty, card.website.isEmpty || card.name.isEmpty else { return }
        isLookingUp = true
        let found = await MapsLookupService.complete(card)
        isLookingUp = false
        // Fill only what the user has not typed in the meantime.
        if draft.name.isEmpty { draft.name = found.name }
        if draft.address.isEmpty { draft.address = found.address }
        if draft.city.isEmpty { draft.city = found.city }
        if draft.phone.isEmpty { draft.phone = found.phone }
        if draft.website.isEmpty { draft.website = found.website }
    }

    private func field(_ title: String, text: Binding<String>, prompt: String, symbol: String, recognized: Bool) -> some View {
        LabeledContent {
            HStack(spacing: Theme.Spacing.xs) {
                TextField(title, text: text, prompt: Text(prompt))
                    .labelsHidden()
                Image(systemName: recognized ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(recognized ? Theme.paid : Color.secondary.opacity(0.5))
                    .help(recognized ? "Rozpoznane ze schowka" : "Nie rozpoznano – uzupełnij ręcznie")
            }
        } label: {
            Label(title, systemImage: symbol)
        }
    }

    private func save() {
        let name = draft.name.trimmed
        guard !name.isEmpty, !didSave else { return }
        didSave = true
        var clientDraft = ClientDraft()
        clientDraft.company = name
        clientDraft.phone = MapsCardParser.normalizePhone(draft.phone) ?? draft.phone.trimmed
        clientDraft.city = draft.city
        clientDraft.website = draft.website
        clientDraft.address = draft.address
        clientDraft.mapsURL = draft.mapsURL
        clientDraft.industry = draft.industry
        clientDraft.source = draft.mapsURL.contains("apple.com") ? .other : .googleMaps
        clientDraft.stage = .new
        // No date: the lead waits in the calling queue as „Nowy – pierwszy kontakt”.
        clientDraft.nextAction = ""
        clientDraft.nextDate = nil
        clientDraft.historyNote = "Dodano z Map"
        let client = withAnimation(Theme.snappy) {
            ClientService(context: context).create(from: clientDraft)
        }
        dismiss()
        appState.openClient(client.id)
        appState.showToast("Dodano: \(client.company)", symbol: "checkmark.circle")
    }
}

private struct DuplicateWarning: View {
    let clients: [Client]
    let onOpen: (Client) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label("Ten klient chyba już jest w CashDesk", systemImage: "exclamationmark.triangle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Theme.today)
            ForEach(clients.prefix(3)) { client in
                HStack(spacing: Theme.Spacing.xs) {
                    AvatarView(name: client.company, size: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(client.company).font(.callout.weight(.medium)).lineLimit(1)
                        Text([client.phone, client.city].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    StageBadge(stage: client.stage, compact: true)
                    Button("Otwórz istniejącego") { onOpen(client) }
                        .controlSize(.small)
                }
            }
        }
        .padding(Theme.Spacing.s)
        .background(Theme.today.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .strokeBorder(Theme.today.opacity(0.4), lineWidth: 1)
        }
    }
}
