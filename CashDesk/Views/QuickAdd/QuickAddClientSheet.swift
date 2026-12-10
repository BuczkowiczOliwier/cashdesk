import SwiftData
import SwiftUI

/// ⌘N – the fastest way to capture a lead. Enter saves.
struct QuickAddClientSheet: View {
    var initialStage: PipelineStage = .new

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \Package.sortOrder) private var queriedPackages: [Package]
    private var packages: [Package] { queriedPackages.alive }
    @State private var draft = ClientDraft()
    @State private var hasNextStep = true
    @State private var didSave = false
    @FocusState private var focusesCompany: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                AvatarView(name: draft.company.isEmpty ? "?" : draft.company, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Nowy klient")
                        .font(.title3.weight(.semibold))
                    Text(initialStage == .new ? "Dodaj firmę do lejka" : "Etap: \(initialStage.title)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Form {
                Section {
                    TextField("Firma", text: $draft.company, prompt: Text("Nazwa firmy (wymagana)"))
                        .focused($focusesCompany)
                    TextField("Osoba", text: $draft.person, prompt: Text("Imię i nazwisko"))
                    TextField("Telefon", text: $draft.phone, prompt: Text("+48 600 000 000"))
                    TextField("E-mail", text: $draft.email, prompt: Text("biuro@firma.pl"))
                    TextField("Miasto", text: $draft.city, prompt: Text("Rzeszów"))
                }
                Section {
                    Picker("Źródło", selection: $draft.source) {
                        ForEach(LeadSource.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Pakiet", selection: packageSelection) {
                        Text("Bez pakietu").tag(String?.none)
                        ForEach(packages) { package in
                            Text("\(package.name) – \(Formatters.currency(package.price))").tag(Optional(package.name))
                        }
                    }
                }
                Section {
                    Toggle("Zaplanuj pierwszy krok", isOn: $hasNextStep)
                    if hasNextStep {
                        TextField("Pierwszy krok", text: $draft.nextAction)
                        DatePicker("Termin", selection: nextDateBinding, displayedComponents: .date)
                            .environment(\.locale, Formatters.locale)
                    }
                }
            }
            .formStyle(.columns)

            HStack {
                Text("⏎ zapisuje · Esc zamyka")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("Anuluj") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Dodaj klienta") { save() }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.isValid)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 460)
        .animation(Theme.snappy, value: hasNextStep)
        .onAppear {
            draft.stage = initialStage
            focusesCompany = true
        }
    }

    private var packageSelection: Binding<String?> {
        Binding(
            get: { draft.packageName },
            set: { name in
                draft.packageName = name
                draft.value = packages.first { $0.name == name }?.price ?? 0
            }
        )
    }

    private var nextDateBinding: Binding<Date> {
        Binding(get: { draft.nextDate ?? .now }, set: { draft.nextDate = $0 })
    }

    private func save() {
        guard draft.isValid, !didSave else { return }
        didSave = true
        var final = draft
        if !hasNextStep {
            final.nextAction = ""
            final.nextDate = nil
        }
        let client = withAnimation(Theme.snappy) {
            ClientService(context: context).create(from: final)
        }
        dismiss()
        appState.openClient(client.id)
    }
}

#Preview {
    QuickAddClientSheet()
        .environment(AppState())
        .modelContainer(PreviewData.container)
}
