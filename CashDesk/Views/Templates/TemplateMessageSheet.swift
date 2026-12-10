import SwiftData
import SwiftUI

/// „Wiadomość z szablonu” for one client: pick, preview, copy or open in Mail.
struct TemplateMessageSheet: View {
    let client: Client
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \MessageTemplate.sortOrder) private var queriedTemplates: [MessageTemplate]
    private var templates: [MessageTemplate] { queriedTemplates.alive }
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName
    @State private var selection: MessageTemplate.ID?
    @State private var recordsSending = true
    @State private var didCopy = false
    @AppStorage(AppSettings.Key.includeSignature) private var includeSignatureByDefault = true
    @State private var includesSignature = true
    @State private var signature: NSAttributedString?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                AvatarView(name: client.company, size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Wiadomość z szablonu").font(.title3.weight(.semibold))
                    Text(client.company).foregroundStyle(.secondary).lineLimit(1)
                }
            }

            if templates.isEmpty {
                ContentUnavailableView("Brak szablonów", systemImage: "text.bubble",
                                       description: Text("Dodaj szablon w sekcji „Szablony”."))
                    .frame(height: 300)
            } else {
                HStack(alignment: .top, spacing: Theme.Spacing.m) {
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(templates) { template in
                                TemplateListRow(
                                    title: template.name.isEmpty ? "Bez nazwy" : template.name,
                                    subtitle: template.kind.title,
                                    symbol: "text.bubble",
                                    isSelected: template.id == selection
                                ) {
                                    selection = template.id
                                }
                            }
                        }
                        .padding(4)
                    }
                    .frame(width: 210)
                    .background(Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))

                    preview
                }
                .frame(height: 360)
            }

            if client.email.trimmed.isEmpty {
                Label("Klient nie ma adresu e-mail – Mail otworzy się bez odbiorcy.", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(Theme.today)
            }

            HStack(spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Zapisz w historii i zaplanuj follow-up", isOn: $recordsSending)
                        .help("Wpis w historii, Do kontaktu → Skontaktowano, follow-up za 3 dni (oferta: telefon za 2 dni)")
                    if SignatureStore.isEmpty(signature) {
                        Text("Stopkę e-mail ustawisz w sekcji Szablony → Stopka e-mail.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Toggle("Dołącz stopkę", isOn: $includesSignature)
                    }
                }
                Spacer()
                Button("Anuluj") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(didCopy ? "Skopiowano ✓" : "Kopiuj") { copy() }
                    .disabled(selectedTemplate == nil)
                Button("Otwórz w Mailu") { openInMail() }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
                    .disabled(selectedTemplate == nil)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 760)
        .onAppear {
            selection = selection ?? suggestedTemplate?.id
            signature = SignatureStore.load()
            includesSignature = includeSignatureByDefault
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let message {
                LabeledContent("Do:") { Text(message.recipient.isEmpty ? "—" : message.recipient) }
                LabeledContent("Temat:") { Text(message.subject).fontWeight(.medium) }
                Divider()
                // Exactly what Mail receives: the body and the formatted signature.
                RichTextView(text: MailComposer.attributedBody(message, signature: activeSignature))
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
            }
        }
        .font(.callout)
        .padding(Theme.Spacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .strokeBorder(Theme.cardBorder, lineWidth: 1)
        }
    }

    private var activeSignature: NSAttributedString? {
        includesSignature ? signature : nil
    }

    private var selectedTemplate: MessageTemplate? {
        templates.first { $0.id == selection }
    }

    private var message: ComposedMessage? {
        selectedTemplate.map { MessageService(context: context).compose($0, for: client, myName: ownerName) }
    }

    /// Picks the template that fits the client's stage.
    private var suggestedTemplate: MessageTemplate? {
        let kind: TemplateKind = switch client.stage {
        case .new: .firstContact
        case .contacted: .followUp
        case .offer, .negotiation: .offer
        case .inProgress: client.unpaidAmount > 0 ? .paymentReminder : .followUp
        case .done: .review
        case .lost: .followUp
        }
        return templates.first { $0.kind == kind } ?? templates.first
    }

    private func copy() {
        guard !didCopy, let message, let template = selectedTemplate else { return }
        MailComposer.copy(message, signature: activeSignature)
        record(template)
        didCopy = true
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            dismiss()
        }
    }

    private func openInMail() {
        guard let message, let template = selectedTemplate else { return }
        MailComposer.openInMail(message, signature: activeSignature)
        record(template)
        dismiss()
    }

    private func record(_ template: MessageTemplate) {
        guard recordsSending else { return }
        withAnimation(Theme.snappy) {
            let outcome = MessageService(context: context).recordSent(template, to: client)
            appState.addedActivity(outcome: outcome, for: client)
        }
    }
}
