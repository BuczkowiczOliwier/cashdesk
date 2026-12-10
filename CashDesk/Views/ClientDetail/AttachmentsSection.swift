import AppKit
import QuickLook
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Files of the client: add with + or by dropping from Finder; open, preview, save, rename, delete.
struct AttachmentsSection: View {
    let client: Client
    @Environment(\.modelContext) private var context
    @State private var isImporting = false
    @State private var isDropTargeted = false
    @State private var previewURL: URL?
    @State private var errorMessage: String?

    var body: some View {
        let attachments = client.attachments.alive.sorted { $0.addedAt > $1.addedAt }
        InspectorSection(title: "Załączniki", symbol: "paperclip") {
            if !attachments.isEmpty {
                Text("\(attachments.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Button("Dodaj pliki", systemImage: "plus") { isImporting = true }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Dodaj pliki (możesz też przeciągnąć je tutaj z Findera)")
        } content: {
            if attachments.isEmpty {
                DropHint(isTargeted: isDropTargeted) { isImporting = true }
            } else {
                VStack(spacing: 0) {
                    ForEach(attachments) { attachment in
                        AttachmentRow(attachment: attachment, onPreview: { preview(attachment) }, onError: show)
                        if attachment.id != attachments.last?.id { Divider() }
                    }
                }
                Text("Przeciągnij pliki tutaj, aby dodać kolejne.")
                    .font(.caption)
                    .foregroundStyle(isDropTargeted ? Theme.brandText : Color.secondary)
            }
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .strokeBorder(Theme.brand, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            add(urls.filter(\.isFileURL))
        } isTargeted: { targeted in
            withAnimation(.easeOut(duration: 0.15)) { isDropTargeted = targeted }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): add(urls)
            case .failure(let error): show(error.localizedDescription)
            }
        }
        .quickLookPreview($previewURL)
        .alert("Nie udało się dodać pliku", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    @discardableResult
    private func add(_ urls: [URL]) -> Bool {
        guard !urls.isEmpty else { return false }
        let service = AttachmentService(context: context)
        var failures: [String] = []
        withAnimation(Theme.snappy) {
            for url in urls {
                do {
                    try service.addFile(at: url, contentType: Self.contentType(of: url), to: client)
                } catch {
                    failures.append(error.localizedDescription)
                }
            }
        }
        if !failures.isEmpty { show(failures.joined(separator: "\n")) }
        return failures.count < urls.count
    }

    private func preview(_ attachment: Attachment) {
        do {
            previewURL = try AttachmentService.temporaryURL(for: attachment)
        } catch {
            show(error.localizedDescription)
        }
    }

    private func show(_ message: String) {
        errorMessage = message
    }

    static func contentType(of url: URL) -> String {
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)
            ?? UTType(filenameExtension: url.pathExtension)
            ?? .data
        return type.identifier
    }
}

/// Empty state: a dashed drop area.
private struct DropHint: View {
    let isTargeted: Bool
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            VStack(spacing: 4) {
                Image(systemName: "tray.and.arrow.down")
                    .font(.title3)
                    .foregroundStyle(isTargeted ? Theme.brandText : Color.secondary)
                Text(isTargeted ? "Upuść, aby dodać" : "Przeciągnij pliki tutaj albo kliknij, aby wybrać")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("Oferty, umowy, logo, zdjęcia – do 100 MB na plik")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, minHeight: 84)
            .background(isTargeted ? Theme.brandSoft : Color.clear, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
