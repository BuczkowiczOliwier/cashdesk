import SwiftUI

struct TemplateEditor: View {
    @Bindable var template: MessageTemplate
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName
    @State private var showsPreview = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            TextField("Nazwa szablonu", text: $template.name)
                .textFieldStyle(.plain)
                .font(.title2.weight(.bold))
            Picker("Rodzaj", selection: $template.kind) {
                ForEach(TemplateKind.allCases) { Text($0.title).tag($0) }
            }
            .fixedSize()
            .help("Rodzaj decyduje, co stanie się po wysłaniu (np. oferta przenosi klienta do „Oferta wysłana”)")

            VariableChips { variable in
                template.body = TemplateRenderer.appending(variable, to: template.body)
            }

            ZStack {
                if showsPreview {
                    ScrollView {
                        Text(TemplateRenderer.render(template.body, with: Self.sampleContext(myName: ownerName)))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Theme.Spacing.s)
                    }
                } else {
                    TextEditor(text: $template.body)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        .padding(Theme.Spacing.xs)
                }
            }
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 1)
            }

            HStack {
                Toggle("Podgląd z przykładowymi danymi", isOn: $showsPreview)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Text("Temat w Mailu: „\(TemplateRenderer.subjectTemplate)”")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    static func sampleContext(myName: String) -> TemplateContext {
        TemplateContext(person: "Pani Anno", company: "Salon Fryzjerski „Nożyczki”", website: "nozyczki.pl",
                        city: "Przemyśl", packageName: "Wizytówka", price: Formatters.currency(1_500),
                        myName: myName.trimmed.isEmpty ? "Jan Kowalski" : myName)
    }
}

/// Clickable `{zmienne}` – appended to the template.
struct VariableChips: View {
    let insert: (TemplateVariable) -> Void

    var body: some View {
        FlowLayout(spacing: 6, lineSpacing: 6) {
            Text("Wstaw:")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(TemplateVariable.allCases) { variable in
                Button(variable.token) { insert(variable) }
                    .buttonStyle(.chip(Theme.brandText))
                    .help("Wstaw: \(variable.title)")
            }
        }
    }
}
