import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query(sort: \Client.company) private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }

    var body: some View {
        NavigationSplitView {
            SidebarView(clients: clients)
                .navigationSplitViewColumnWidth(min: 210, ideal: 232, max: 300)
        } detail: {
            // Fixed limits only: a column minimum that depends on content or state can change while
            // AppKit resolves constraints (e.g. when the window moves to a screen with another scale),
            // which loops `_postWindowNeedsUpdateConstraints` and crashes.
            DetailRouter(selection: appState.selection)
                .frame(minWidth: 400, maxWidth: .infinity, maxHeight: .infinity)
                .inspector(isPresented: appState.binding(\.isInspectorPresented)) {
                    InspectorHost(client: selectedClient)
                        .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
                        .inspectorColumnWidth(min: 360, ideal: 400, max: 560)
                }
                .toolbar { MainToolbar() }
        }
        .onExitCommand {
            if appState.isInspectorPresented { withAnimation(Theme.snappy) { appState.closeInspector() } }
        }
        .sheet(isPresented: appState.binding(\.isQuickAddPresented)) {
            QuickAddClientSheet(initialStage: appState.quickAddStage)
        }
        .sheet(item: appState.binding(\.lostReasonRequest)) { request in
            if let client = client(with: request.id) {
                LostReasonSheet(client: client)
            }
        }
        .sheet(item: appState.binding(\.templateMessageRequest)) { request in
            if let client = client(with: request.id) {
                TemplateMessageSheet(client: client)
            }
        }
        .sheet(isPresented: appState.binding(\.isNotificationPromptPresented)) {
            NotificationPermissionSheet()
        }
        .sheet(item: appState.binding(\.mapsImportRequest)) { request in
            MapsImportSheet(card: request.card, looksUpOnline: request.looksUpOnline)
        }
        .sheet(item: appState.binding(\.careMoveRequest)) { request in
            if let client = client(with: request.id) {
                CareMoveSheet(client: client)
            }
        }
        .confirmationDialog(
            deletionTitle,
            isPresented: deletionBinding,
            titleVisibility: .visible
        ) {
            Button("Usuń klienta", role: .destructive) {
                if let request = appState.deletionRequest, let client = client(with: request.id) {
                    appState.delete(client, context: context)
                }
            }
            Button("Anuluj", role: .cancel) { appState.deletionRequest = nil }
        } message: {
            Text("Historia kontaktu i płatności tego klienta też zostaną usunięte. Tej operacji nie można cofnąć.")
        }
        .overlay(alignment: .top) {
            CelebrationOverlay()
        }
        .overlay(alignment: .bottom) {
            ToastOverlay()
        }
        .onKeyEvent { event, window in
            // ⌘V with no text field focused = new client from the clipboard; in text fields it pastes as usual.
            guard KeyEventMonitor.isCommand(event, "v"), !KeyEventMonitor.isEditingText(in: window) else { return false }
            appState.importFromClipboard()
            return true
        }
        .modifier(AppLifecycleModifier(clients: clients))
        #if DEBUG
        .modifier(PromoDriverModifier())
        #endif
    }

    private var deletionBinding: Binding<Bool> {
        Binding(
            get: { appState.deletionRequest != nil },
            set: { if !$0 { appState.set(\.deletionRequest, nil) } }
        )
    }

    private var deletionTitle: String {
        let name = appState.deletionRequest.flatMap { client(with: $0.id)?.company } ?? "klienta"
        return "Usunąć „\(name)”?"
    }

    private var selectedClient: Client? {
        appState.selectedClientID.flatMap(client(with:))
    }

    private func client(with id: UUID) -> Client? {
        clients.first { $0.id == id }
    }
}

/// Shows the screen chosen in the sidebar.
private struct DetailRouter: View {
    let selection: SidebarItem

    var body: some View {
        switch selection {
        case .dashboard: DashboardView()
        case .pipeline: PipelineView()
        case .clients: ClientsView()
        case .statistics: StatisticsView()
        case .templates: TemplatesView()
        case .realization: RealizationView()
        case .care: CareView()
        }
    }
}

/// The inspector column: the selected client's card or a hint.
private struct InspectorHost: View {
    let client: Client?

    var body: some View {
        if let client {
            ClientInspector(client: client)
                .id(client.id)
        } else {
            ContentUnavailableView(
                "Wybierz klienta",
                systemImage: "person.crop.rectangle",
                description: Text("Kliknij klienta na liście, w lejku lub na pulpicie, aby zobaczyć jego kartę.")
            )
        }
    }
}

private struct MainToolbar: ToolbarContent {
    @Environment(AppState.self) private var appState
    @Environment(\.openWindow) private var openWindow

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                openWindow(id: SceneID.calling)
            } label: {
                Label("Rozpocznij dzwonienie", systemImage: "phone.arrow.up.right")
            }
            .help("Rozpocznij dzwonienie (⇧⌘D)")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                appState.importFromClipboard()
            } label: {
                Label("Nowy klient ze schowka", systemImage: "doc.on.clipboard")
            }
            .help("Nowy klient ze schowka – skopiuj wizytówkę z Map i naciśnij ⌘V")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                appState.showQuickAdd()
            } label: {
                Label("Nowy klient", systemImage: "plus")
            }
            .help("Nowy klient (⌘N)")
        }
        ToolbarItem(placement: .primaryAction) {
            Button {
                withAnimation(Theme.snappy) { appState.isInspectorPresented.toggle() }
            } label: {
                Label("Karta klienta", systemImage: "sidebar.trailing")
            }
            .help("Pokaż lub ukryj kartę klienta (⌥⌘I)")
        }
    }
}

#Preview {
    ContentView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 1300, height: 820)
}
