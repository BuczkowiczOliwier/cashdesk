import SwiftData
import SwiftUI

/// Contact history: composer on top, timeline below (newest first).
struct HistorySection: View {
    let client: Client
    @State private var showsAll = false
    private let initialLimit = 8

    var body: some View {
        let activities = client.sortedActivities
        InspectorSection(title: "Historia kontaktu", symbol: "clock.arrow.circlepath") {
            Text("\(activities.count)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        } content: {
            ActivityComposer(client: client)

            if activities.isEmpty {
                Text("Brak wpisów. Zapisz pierwszy telefon, e-mail lub notatkę.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, Theme.Spacing.xs)
            } else {
                let visible = showsAll ? activities : Array(activities.prefix(initialLimit))
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, activity in
                        TimelineRow(activity: activity, isLast: index == visible.count - 1)
                            .transition(.asymmetric(insertion: .push(from: .top).combined(with: .opacity), removal: .opacity))
                    }
                }
                .animation(Theme.snappy, value: visible.map(\.id))

                if activities.count > initialLimit {
                    Button(showsAll ? "Pokaż mniej" : "Pokaż wszystkie (\(activities.count))") {
                        withAnimation(Theme.snappy) { showsAll.toggle() }
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                }
            }
        }
    }
}

/// New history entry: type, text, ⌘⏎ to save.
struct ActivityComposer: View {
    let client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var type: ActivityType = .call
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Picker("Typ wpisu", selection: $type) {
                ForEach(ActivityType.userSelectable) { type in
                    Image(systemName: type.symbol)
                        .accessibilityLabel(type.title)
                        .tag(type)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .help("Typ wpisu: \(type.title)")

            TextField(placeholder, text: $text, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...6)
                .focused($isFocused)

            HStack {
                Text(type.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    save()
                } label: {
                    HStack(spacing: 6) {
                        Text("Zapisz")
                        Text("⌘⏎").font(.caption).opacity(0.7)
                    }
                }
                .buttonStyle(.brand)
                .disabled(text.trimmed.isEmpty)
                .help("Zapisz wpis w historii (⌘⏎)")
            }
        }
        .onChange(of: appState.saveActivityRequest) { save() }
    }

    private var placeholder: String {
        switch type {
        case .call: "Jak poszła rozmowa?"
        case .email: "O czym był e-mail?"
        case .meeting: "Ustalenia ze spotkania…"
        case .offer: "Co zawierała oferta?"
        case .note, .system: "Notatka…"
        }
    }

    private func save() {
        let entry = text.trimmed
        guard !entry.isEmpty else { return }
        withAnimation(Theme.snappy) {
            let result = ClientService(context: context).addActivity(to: client, type: type, text: entry)
            appState.addedActivity(outcome: result.outcome, for: client)
        }
        text = ""
        isFocused = true
    }
}

/// One entry of the timeline with an icon on a vertical line.
struct TimelineRow: View {
    let activity: Activity
    let isLast: Bool
    @Environment(\.modelContext) private var context
    @State private var isHovering = false
    @State private var confirmsDelete = false

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            VStack(spacing: 0) {
                Image(systemName: activity.type.symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(activity.isSystem ? Color.secondary : Theme.brandText)
                    .frame(width: 22, height: 22)
                    .background(activity.isSystem ? Theme.subtleFill : Theme.brandSoft, in: Circle())
                if !isLast {
                    Rectangle()
                        .fill(Theme.cardBorder)
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(activity.isSystem ? "System" : activity.type.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Text(Formatters.relativeDateTime(activity.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    if isHovering {
                        Button("Usuń wpis", systemImage: "trash") { confirmsDelete = true }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Usuń wpis")
                    }
                }
                Text(activity.text)
                    .font(activity.isSystem ? .caption : .callout)
                    .foregroundStyle(activity.isSystem ? HierarchicalShapeStyle.secondary : .primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, Theme.Spacing.s)
        }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Kopiuj tekst", systemImage: "doc.on.doc") { SystemActions.copy(activity.text) }
            Button("Usuń wpis", systemImage: "trash", role: .destructive) { confirmsDelete = true }
        }
        .confirmationDialog("Usunąć ten wpis z historii?", isPresented: $confirmsDelete) {
            Button("Usuń", role: .destructive) {
                ClientService(context: context).deleteActivity(activity)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
