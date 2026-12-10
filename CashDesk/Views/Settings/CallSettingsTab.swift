import SwiftData
import SwiftUI

/// Ustawienia → Dzwonienie: the global call script and the offer sent after „Zainteresowany”.
struct CallSettingsTab: View {
    @AppStorage(AppSettings.Key.callScript) private var callScript = AppSettings.Default.callScript
    @AppStorage(AppSettings.Key.callOfferTemplateID) private var offerTemplateID = ""
    @Query(sort: \MessageTemplate.sortOrder) private var queriedTemplates: [MessageTemplate]
    private var templates: [MessageTemplate] { queriedTemplates.alive }

    var body: some View {
        Form {
            Section {
                TextEditor(text: $callScript)
                    .font(.callout)
                    .frame(height: 170)
                    .scrollContentBackground(.hidden)
                HStack {
                    Text("Widoczne na każdej karcie w trybie dzwonienia. Działa zmienna {moje_imie}.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Przywróć domyślne") { callScript = DefaultContent.callScript }
                        .controlSize(.small)
                }
            } header: {
                Text("Skrypt i argumenty sprzedażowe")
            }

            Section {
                Picker("Szablon oferty", selection: $offerTemplateID) {
                    Text("Pierwszy szablon „Oferta”").tag("")
                    ForEach(templates) { template in
                        Text(template.name.isEmpty ? "Bez nazwy" : template.name).tag(template.id.uuidString)
                    }
                }
                Text("Po „Zainteresowany” otwiera się nowy e-mail w Mailu z tym szablonem i Twoją stopką. Treść edytujesz w sekcji Szablony – działają m.in. {firma} / {nazwa_firmy}, {strona}, {osoba} / {imie}.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Oferta po rozmowie")
            }
        }
        .formStyle(.grouped)
    }
}
