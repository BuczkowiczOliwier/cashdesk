import AppKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// One file: icon, name, size and date. Double-click opens it, drag it out to Finder or Mail.
struct AttachmentRow: View {
    let attachment: Attachment
    let onPreview: () -> Void
    let onError: (String) -> Void

    @Environment(\.modelContext) private var context
    @State private var isHovering = false
    @State private var confirmsDelete = false
    @State private var isRenaming = false
    @State private var newName = ""

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(nsImage: NSWorkspace.shared.icon(for: UTType(attachment.contentType) ?? .data))
                .resizable()
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(attachment.fileName)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("\(AttachmentService.formattedSize(attachment.byteCount)) · \(Formatters.relativeDay(attachment.addedAt))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer(minLength: 4)

            if isHovering {
                HStack(spacing: Theme.Spacing.xs) {
                    Button("Podgląd", systemImage: "eye", action: onPreview)
                        .help("Szybki podgląd")
                    Button("Otwórz", systemImage: "arrow.up.forward.app", action: open)
                        .help("Otwórz w domyślnej aplikacji")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture(count: 2, perform: open)
        .onDrag(dragProvider)
        .help("\(attachment.fileName)\nKliknij dwukrotnie, aby otworzyć")
        .contextMenu {
            Button("Otwórz", systemImage: "arrow.up.forward.app", action: open)
            Button("Szybki podgląd", systemImage: "eye", action: onPreview)
            Button("Zapisz kopię…", systemImage: "square.and.arrow.down", action: saveCopy)
            Button("Pokaż w Finderze", systemImage: "folder", action: reveal)
            Divider()
            Button("Zmień nazwę…", systemImage: "pencil") {
                newName = attachment.fileName
                isRenaming = true
            }
            Button("Usuń…", systemImage: "trash", role: .destructive) { confirmsDelete = true }
        }
        .confirmationDialog("Usunąć „\(attachment.fileName)”?", isPresented: $confirmsDelete) {
            Button("Usuń", role: .destructive) {
                AttachmentService(context: context).delete(attachment)
            }
        } message: {
            Text("Plik zostanie usunięty z CashDesk. Tej operacji nie można cofnąć.")
        }
        .alert("Zmień nazwę pliku", isPresented: $isRenaming) {
            TextField("Nazwa", text: $newName)
            Button("Zapisz") { AttachmentService(context: context).rename(attachment, to: newName) }
            Button("Anuluj", role: .cancel) {}
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(attachment.fileName), \(AttachmentService.formattedSize(attachment.byteCount))")
        .accessibilityAction(named: "Otwórz", open)
        .accessibilityAction(named: "Podgląd", onPreview)
    }

    private func temporaryURL() -> URL? {
        do {
            return try AttachmentService.temporaryURL(for: attachment)
        } catch {
            onError(error.localizedDescription)
            return nil
        }
    }

    private func open() {
        guard let url = temporaryURL() else { return }
        NSWorkspace.shared.open(url)
    }

    private func reveal() {
        guard let url = temporaryURL() else { return }
        SystemActions.revealInFinder(url)
    }

    private func saveCopy() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = attachment.fileName
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try attachment.data.write(to: url, options: .atomic)
        } catch {
            onError("Nie udało się zapisać pliku: \(error.localizedDescription)")
        }
    }

    private func dragProvider() -> NSItemProvider {
        guard let url = temporaryURL(), let provider = NSItemProvider(contentsOf: url) else { return NSItemProvider() }
        provider.suggestedName = attachment.fileName
        return provider
    }
}
