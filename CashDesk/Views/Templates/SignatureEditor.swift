import SwiftUI

/// „Stopka e-mail”: paste a formatted signature (with links and a logo) that goes under template messages.
struct SignatureEditor: View {
    @State private var signature = SignatureStore.load() ?? NSAttributedString()
    @State private var isImportingHTML = false
    @State private var pendingSave: Task<Void, Never>?
    @AppStorage(AppSettings.Key.includeSignature) private var includeByDefault = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text("Stopka e-mail")
                    .font(.title2.weight(.bold))
                Text("Wklej tu swoją stopkę – skopiowaną z Maila, Gmaila, Worda albo strony. Formatowanie, kolory, linki i logo zostaną zachowane. Stopka trafi pod każdą wiadomość wysłaną z szablonu.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            RichTextView(text: signature, isEditable: true) { newValue in
                signature = newValue
                scheduleSave()
            }
            .frame(minHeight: 200, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                if SignatureStore.isEmpty(signature) {
                    Text("Wklej stopkę (⌘V) albo napisz ją tutaj…")
                        .font(.callout)
                        .foregroundStyle(Color.gray)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
            }

            HStack(spacing: Theme.Spacing.s) {
                Button("Wklej kod HTML…", systemImage: "chevron.left.forwardslash.chevron.right") {
                    isImportingHTML = true
                }
                .help("Masz stopkę z generatora (kod HTML)? Wklej kod, a zamienię go na gotową stopkę.")
                Button("Wyczyść", systemImage: "trash", role: .destructive) {
                    signature = NSAttributedString()
                    saveNow()
                }
                .disabled(SignatureStore.isEmpty(signature))
                Spacer()
                Toggle("Dołączaj do wiadomości z szablonów", isOn: $includeByDefault)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            Label("Skąd wziąć stopkę? W Mailu: Ustawienia → Podpisy, zaznacz podpis i skopiuj go (⌘A, ⌘C). W Gmailu: otwórz wysłaną wiadomość i skopiuj stopkę spod treści.", systemImage: "lightbulb")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onDisappear(perform: saveNow)
        .sheet(isPresented: $isImportingHTML) {
            HTMLSignatureImportSheet { imported in
                signature = imported
                saveNow()
            }
        }
    }

    /// Typing saves after a short pause instead of on every key press.
    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            SignatureStore.save(signature)
        }
    }

    private func saveNow() {
        pendingSave?.cancel()
        SignatureStore.save(signature)
    }
}

/// Paste HTML from a signature generator and see the result before using it.
private struct HTMLSignatureImportSheet: View {
    let onUse: (NSAttributedString) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var html = ""
    @State private var preview: NSAttributedString?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text("Stopka z kodu HTML")
                .font(.title3.weight(.semibold))
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kod HTML").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    TextEditor(text: $html)
                        .font(.system(.caption, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: Theme.Radius.small))
                        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(Theme.cardBorder) }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Podgląd").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    RichTextView(text: preview ?? NSAttributedString())
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small))
                        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(Theme.cardBorder) }
                }
            }
            .frame(height: 280)

            HStack {
                Spacer()
                Button("Anuluj") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Użyj tej stopki") {
                    if let preview { onUse(preview) }
                    dismiss()
                }
                .buttonStyle(.brand)
                .keyboardShortcut(.defaultAction)
                .disabled(SignatureStore.isEmpty(preview))
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 720)
        .task(id: html) {
            // Convert after a short pause; HTML import uses WebKit and is too slow for every key press.
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            preview = SignatureStore.attributedString(fromHTML: html)
        }
    }
}
