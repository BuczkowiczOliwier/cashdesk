import SwiftData
import SwiftUI

/// What is open on the right side of the Templates screen.
enum TemplatesSelection: Hashable {
    case signature
    case template(UUID)
}

/// Templates screen: a simple list on the left (e-mail signature + templates), editor on the right.
/// The list is a plain stack of rows rather than `List`: inside the detail column a `List`
/// picked up extra insets and reacted to double-clicks in its empty area.
struct TemplatesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \MessageTemplate.sortOrder) private var queriedTemplates: [MessageTemplate]
    private var templates: [MessageTemplate] { queriedTemplates.alive }
    @State private var selection: TemplatesSelection?
    @State private var pendingDeletion: MessageTemplate?

    /// Falls back to the first template, so the editor is never empty.
    private var current: TemplatesSelection {
        if let selection {
            if case .template(let id) = selection, !templates.contains(where: { $0.id == id }) {
                return templates.first.map { TemplatesSelection.template($0.id) } ?? .signature
            }
            return selection
        }
        return templates.first.map { TemplatesSelection.template($0.id) } ?? .signature
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 260)
                .frame(maxHeight: .infinity)
                .background(Theme.subtleFill)
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Szablony")
        .toolbar {
            ToolbarItem {
                Button("Nowy szablon", systemImage: "square.and.pencil") { addTemplate() }
                    .help("Nowy szablon")
            }
        }
        .confirmationDialog(
            "Usunąć szablon „\(pendingDeletion?.name ?? "")”?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })
        ) {
            Button("Usuń", role: .destructive) {
                if let template = pendingDeletion { delete(template) }
            }
        }
    }

    // MARK: Left column

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                groupTitle("Stopka")
                TemplateListRow(
                    title: "Stopka e-mail",
                    subtitle: "Pod każdą wiadomością z szablonu",
                    symbol: "signature",
                    isSelected: current == .signature
                ) {
                    selection = .signature
                }

                groupTitle("Szablony").padding(.top, Theme.Spacing.s)
                if templates.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text("Brak szablonów.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button("Przywróć domyślne") { DefaultContent.seedIfNeeded(in: context) }
                            .buttonStyle(.link)
                    }
                    .padding(.horizontal, Theme.Spacing.s)
                }
                ForEach(Array(templates.enumerated()), id: \.element.id) { index, template in
                    TemplateListRow(
                        title: template.name.isEmpty ? "Bez nazwy" : template.name,
                        subtitle: template.body.replacingOccurrences(of: "\n", with: " "),
                        symbol: "text.bubble",
                        isSelected: current == .template(template.id)
                    ) {
                        selection = .template(template.id)
                    }
                    .contextMenu {
                        Button("Duplikuj", systemImage: "plus.square.on.square") { duplicate(template) }
                        Button("Przenieś wyżej", systemImage: "arrow.up") { move(template, by: -1) }
                            .disabled(index == 0)
                        Button("Przenieś niżej", systemImage: "arrow.down") { move(template, by: 1) }
                            .disabled(index == templates.count - 1)
                        Divider()
                        Button("Usuń…", systemImage: "trash", role: .destructive) { pendingDeletion = template }
                    }
                }
            }
            .padding(Theme.Spacing.xs)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: Theme.Spacing.xs) {
                Button("Dodaj szablon", systemImage: "plus") { addTemplate() }
                    .help("Dodaj szablon")
                Button("Usuń szablon", systemImage: "minus") {
                    if case .template(let id) = current {
                        pendingDeletion = templates.first { $0.id == id }
                    }
                }
                .disabled(current == .signature)
                .help("Usuń zaznaczony szablon")
                Spacer()
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, 6)
            .background(.bar)
        }
    }

    private func groupTitle(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.top, Theme.Spacing.xs)
            .padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: Right column

    @ViewBuilder
    private var detail: some View {
        switch current {
        case .signature:
            SignatureEditor()
        case .template(let id):
            if let template = templates.first(where: { $0.id == id }) {
                TemplateEditor(template: template)
                    .id(template.id)
            } else {
                SignatureEditor()
            }
        }
    }

    // MARK: Actions

    private func addTemplate() {
        let template = MessageTemplate(
            name: "Nowy szablon",
            body: "Dzień dobry {osoba},\n\n\n\nPozdrawiam\n{moje_imie}",
            sortOrder: (templates.map(\.sortOrder).max() ?? -1) + 1
        )
        context.insert(template)
        selection = .template(template.id)
    }

    private func duplicate(_ template: MessageTemplate) {
        let copy = MessageTemplate(name: template.name + " (kopia)", body: template.body,
                                   sortOrder: (templates.map(\.sortOrder).max() ?? 0) + 1, kind: template.kind)
        context.insert(copy)
        selection = .template(copy.id)
    }

    private func delete(_ template: MessageTemplate) {
        if current == .template(template.id) {
            selection = templates.first { $0.id != template.id }.map { TemplatesSelection.template($0.id) } ?? .signature
        }
        pendingDeletion = nil
        context.delete(template)
        try? context.save()
    }

    private func move(_ template: MessageTemplate, by offset: Int) {
        var ordered = templates
        guard let index = ordered.firstIndex(where: { $0.id == template.id }) else { return }
        let target = index + offset
        guard ordered.indices.contains(target) else { return }
        ordered.swapAt(index, target)
        for (position, item) in ordered.enumerated() where item.sortOrder != position {
            item.sortOrder = position
        }
    }
}

/// One selectable row of a templates list (Templates screen, message sheet).
struct TemplateListRow: View {
    let title: String
    let subtitle: String
    let symbol: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                Image(systemName: symbol)
                    .foregroundStyle(isSelected ? Theme.brandText : Color.secondary)
                    .frame(width: 18)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, Theme.Spacing.xs)
            .background(background, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return Theme.brandSoft }
        return isHovering ? Theme.subtleFill : .clear
    }
}

#Preview {
    TemplatesView()
        .modelContainer(PreviewData.container)
        .frame(width: 900, height: 600)
}
