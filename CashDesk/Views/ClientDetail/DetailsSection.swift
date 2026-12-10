import SwiftData
import SwiftUI

/// Editable client data.
struct DetailsSection: View {
    @Bindable var client: Client
    @Environment(\.modelContext) private var context
    @Query(sort: \Package.sortOrder) private var queriedPackages: [Package]
    private var packages: [Package] { queriedPackages.alive }

    var body: some View {
        InspectorSection(title: "Dane", symbol: "person.text.rectangle") {
            Grid(alignment: .leading, horizontalSpacing: Theme.Spacing.s, verticalSpacing: Theme.Spacing.xs) {
                field("Osoba", text: $client.person, prompt: "Imię i nazwisko")
                field("Telefon", text: $client.phone, prompt: "+48 600 000 000")
                field("E-mail", text: $client.email, prompt: "biuro@firma.pl")
                field("Strona", text: $client.website, prompt: "firma.pl")
                field("Adres", text: $client.address, prompt: "ul. Długa 5, 35-001 Rzeszów")
                field("Miasto", text: $client.city, prompt: "Rzeszów")
                field("Branża", text: $client.industry, prompt: "np. Piekarnia")

                GridRow {
                    label("Mapa")
                    HStack(spacing: 4) {
                        TextField("Mapa", text: $client.mapsURL, prompt: Text("Link do Map Google / Apple"))
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                        if let url = URL(string: client.mapsURL.trimmed), url.scheme != nil {
                            Link(destination: url) { Image(systemName: "map") }
                                .help("Otwórz w Mapach")
                        }
                    }
                }

                GridRow {
                    label("Źródło")
                    Picker("Źródło", selection: $client.source) {
                        ForEach(LeadSource.allCases) { source in
                            Label(source.title, systemImage: source.symbol).tag(source)
                        }
                    }
                    .labelsHidden()
                }

                GridRow {
                    label("Pakiet")
                    Picker("Pakiet", selection: packageBinding) {
                        Text("Bez pakietu").tag(String?.none)
                        ForEach(packages) { package in
                            // Name only: a menu as wide as „Sklep internetowy – 7500 zł” would not fit the card.
                            Text(package.name).tag(Optional(package.name))
                        }
                        if let name = client.packageName, !packages.contains(where: { $0.name == name }) {
                            Text(name).tag(Optional(name))
                        }
                    }
                    .labelsHidden()
                    .help("Wybór pakietu ustawia wartość oferty")
                }

                GridRow {
                    label("Wartość")
                    HStack(spacing: 4) {
                        TextField("0", value: $client.value, format: .number.locale(Formatters.locale).precision(.fractionLength(0...2)))
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("zł").foregroundStyle(.secondary)
                    }
                }

                GridRow {
                    label("Szansa")
                    Text("\(Formatters.percent(client.stage.probability)) · realnie \(Formatters.currency(client.weightedValue))")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .help("Szansa wynika z etapu lejka")
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Notatki")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                NotesEditor(text: $client.notes)
            }
            .padding(.top, Theme.Spacing.xxs)

            VStack(alignment: .leading, spacing: 4) {
                Text("Argumenty dla tego klienta (tryb dzwonienia)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                NotesEditor(text: $client.salesPitch, placeholder: "Np. brak wersji na telefon, zdjęcia z 2015 r., konkurencja ma rezerwacje online")
            }
        }
        .onChange(of: editSignature) {
            client.touchIfStale()
        }
    }

    /// Any edit of the data counts as a change of the client.
    private var editSignature: String {
        [client.person, client.phone, client.email, client.website, client.city, client.industry,
         client.sourceRaw, client.packageName ?? "", String(client.value), client.notes,
         client.address, client.mapsURL, client.salesPitch].joined(separator: "|")
    }

    private var packageBinding: Binding<String?> {
        Binding(
            get: { client.packageName },
            set: { name in
                let package = packages.first { $0.name == name }
                ClientService(context: context).applyPackage(package, to: client)
                if package == nil { client.packageName = name }
            }
        )
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .gridColumnAlignment(.trailing)
    }

    private func field(_ title: String, text: Binding<String>, prompt: String) -> some View {
        GridRow {
            label(title)
            TextField(title, text: text, prompt: Text(prompt))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
        }
    }
}

/// TextEditor with a placeholder and a field-like frame.
struct NotesEditor: View {
    @Binding var text: String
    var placeholder = "Co jest nie tak z obecną stroną – argumenty sprzedażowe"

    var body: some View {
        TextEditor(text: $text)
            .font(.callout)
            .scrollContentBackground(.hidden)
            .padding(6)
            .frame(minHeight: 90)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 1)
            }
            .accessibilityLabel("Notatki")
    }
}
