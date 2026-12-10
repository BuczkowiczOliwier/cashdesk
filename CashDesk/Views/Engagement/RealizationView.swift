import SwiftData
import SwiftUI

/// REALIZACJE – websites being built, nearest deadline first.
struct RealizationView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }
    @State private var publishedClient: ClientRef?

    var body: some View {
        let projects = EngagementService.realizationClients(clients)
        let waiting = EngagementService.wonProspects(clients)

        Group {
            if projects.isEmpty && waiting.isEmpty {
                EmptyStateView(
                    title: "Brak stron w realizacji",
                    symbol: ClientEngagement.realization.symbol,
                    message: "Gdy klient się zgodzi, kliknij „Wygrany → Rozpocznij realizację” w jego karcie albo przeciągnij go tutaj z listy."
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        if !waiting.isEmpty {
                            WonProspectsBanner(clients: waiting)
                        }
                        ForEach(projects) { client in
                            RealizationRow(client: client) {
                                publishedClient = ClientRef(id: client.id)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(Theme.Spacing.l)
                    .animation(Theme.snappy, value: projects.map(\.id))
                }
            }
        }
        .navigationTitle("Realizacje")
        .navigationSubtitle(PolishPlural.clients(projects.count))
        .confirmationDialog(
            "Przenieść klienta do Opieki?",
            isPresented: Binding(get: { publishedClient != nil }, set: { if !$0 { publishedClient = nil } }),
            titleVisibility: .visible
        ) {
            Button("Przenieś do Opieki…") {
                if let ref = publishedClient, let client = clients.first(where: { $0.id == ref.id }) {
                    appState.requestMove(client, to: .care, context: context)
                }
                publishedClient = nil
            }
            Button("Nie teraz", role: .cancel) { publishedClient = nil }
        } message: {
            Text("Strona jest opublikowana. W Opiece zapiszesz abonament, odnowienia domeny i hostingu.")
        }
    }
}

/// One project: phase bar, deadline, amount, payment status and the checklist.
private struct RealizationRow: View {
    let client: Client
    let onPublished: () -> Void
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var showsTasks = false

    var body: some View {
        let status = EngagementService.deadlineStatus(client.projectDeadline)
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .center, spacing: Theme.Spacing.s) {
                AvatarView(name: client.company, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Button {
                        appState.openClient(client.id)
                    } label: {
                        Text(client.company)
                            .font(.headline)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .help("Otwórz kartę klienta")
                    if !client.subtitle.isEmpty {
                        Text(client.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .layoutPriority(1)
                Spacer(minLength: Theme.Spacing.xs)
                Text(client.value > 0 ? Formatters.currency(client.value) : "Bez kwoty")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(client.value > 0 ? Theme.brandText : .secondary)
                PaymentStatusMenu(client: client)
            }

            ProjectPhaseBar(client: client, onPublished: onPublished)

            HStack(spacing: Theme.Spacing.s) {
                DeadlineBadge(date: client.projectDeadline)
                OptionalDateField(title: "Termin oddania", date: deadlineBinding, defaultOffsetDays: 14)
                Spacer(minLength: 0)
                Button {
                    withAnimation(Theme.snappy) { showsTasks.toggle() }
                } label: {
                    Label("Zadania \(client.checklistProgress)", systemImage: showsTasks ? "chevron.up" : "checklist")
                        .monospacedDigit()
                }
                .buttonStyle(.chip)
                .help("Pokaż lub ukryj listę zadań")
            }

            if showsTasks {
                Divider()
                ProjectChecklist(client: client)
                    .transition(.opacity)
            }
        }
        .padding(Theme.Spacing.m)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(borderColor(status), lineWidth: status == .overdue || status == .soon ? 1.5 : 1)
        }
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .contextMenu { ClientActionsMenu(client: client) }
        .accessibilityElement(children: .contain)
    }

    private var deadlineBinding: Binding<Date?> {
        Binding(
            get: { client.projectDeadline },
            set: { EngagementService(context: context).setDeadline($0, for: client) }
        )
    }

    private func borderColor(_ status: DeadlineStatus) -> Color {
        switch status {
        case .overdue: Theme.overdue.opacity(0.7)
        case .soon: Theme.today.opacity(0.7)
        case .normal, .none: Theme.cardBorder
        }
    }
}

/// Won deals from the pipeline that are not in Realizacje yet (e.g. from before this version).
private struct WonProspectsBanner: View {
    let clients: [Client]
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.title3)
                .foregroundStyle(PipelineStage.inProgress.color)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(PolishPlural.clients(clients.count)) z etapem „W realizacji” w lejku")
                    .font(.callout.weight(.semibold))
                Text(clients.map(\.company).joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: Theme.Spacing.xs)
            Button("Przenieś do Realizacji") {
                withAnimation(Theme.snappy) {
                    for client in clients {
                        appState.requestMove(client, to: .realization, context: context)
                    }
                }
            }
            .buttonStyle(.brandSoft)
        }
        .padding(Theme.Spacing.s)
        .background(PipelineStage.inProgress.color.opacity(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(PipelineStage.inProgress.color.opacity(0.3), lineWidth: 1)
        }
    }
}

#Preview {
    RealizationView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 900, height: 700)
}
