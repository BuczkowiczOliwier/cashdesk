import Foundation
import Observation
import SwiftData
import SwiftUI

/// Identifiable wrapper so a client id can drive `.sheet(item:)`.
struct ClientRef: Identifiable, Hashable {
    let id: UUID
}

/// Shown after the first win of a client.
struct Celebration: Identifiable, Equatable {
    let id = UUID()
    let company: String
    let value: Double
    let createdPayments: Int
}

/// A short, discreet message at the bottom of the main window („W schowku nie ma danych firmy”).
struct ToastMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var symbol = "info.circle"
}

/// Company data read from the clipboard, waiting in the preview sheet.
struct MapsImportRequest: Identifiable, Equatable {
    let id = UUID()
    let card: MapsCard
    var looksUpOnline = true
}

/// UI coordination shared by every scene (main window, menu bar, commands).
/// Business rules live in `Services`; this type only decides what to show.
@Observable
final class AppState {
    var selection: SidebarItem = .dashboard
    var selectedClientID: UUID?
    var isInspectorPresented = false

    var isQuickAddPresented = false
    var quickAddStage: PipelineStage = .new

    var lostReasonRequest: ClientRef?
    /// Client waiting for the delete confirmation dialog.
    var deletionRequest: ClientRef?
    var templateMessageRequest: ClientRef?
    var celebration: Celebration?

    var clientSearchText = ""
    /// Incremented to ask the clients list to focus its search field (⌘F).
    var searchFocusRequest = 0
    /// Incremented by ⌘⏎ in the menu; the history composer in the client card saves its entry.
    /// (A plain counter on purpose: publishing the save closure as a focused value made SwiftUI
    /// rebuild the toolbar and menus on every render – an endless update loop and crashes.)
    var saveActivityRequest = 0
    var isNotificationPromptPresented = false

    /// „Nowy klient ze schowka” – the preview sheet.
    var mapsImportRequest: MapsImportRequest?
    /// Moving to Opieka asks for the monthly fee and start date first.
    var careMoveRequest: ClientRef?
    var toast: ToastMessage?

    // MARK: Change-only writes

    /// `@Observable` notifies observers on every assignment, even of an equal value. Lists, tables,
    /// sheets and the inspector write their bindings back while SwiftUI updates them, so plain
    /// assignments would re-render the window in an endless loop. Every write goes through here.
    func set<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<AppState, Value>, _ value: Value) {
        if self[keyPath: keyPath] != value {
            self[keyPath: keyPath] = value
        }
    }

    /// A binding that only writes when the value really changes (use instead of `$appState.x`).
    func binding<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<AppState, Value>) -> Binding<Value> {
        Binding(
            get: { self[keyPath: keyPath] },
            set: { self.set(keyPath, $0) }
        )
    }

    // MARK: Navigation

    func select(_ item: SidebarItem) {
        set(\.selection, item)
    }

    func openClient(_ id: UUID) {
        set(\.selectedClientID, id)
        set(\.isInspectorPresented, true)
    }

    func closeInspector() {
        set(\.isInspectorPresented, false)
    }

    func showQuickAdd(stage: PipelineStage = .new) {
        set(\.quickAddStage, stage)
        set(\.isQuickAddPresented, true)
    }

    func focusSearch() {
        select(.clients)
        searchFocusRequest += 1
    }

    // MARK: Actions with UI side effects

    /// Changing to „Przegrany” first asks for a reason; the first win shows a celebration.
    func requestStageChange(_ client: Client, to stage: PipelineStage, context: ModelContext) {
        guard client.stage != stage else { return }
        if stage == .lost {
            lostReasonRequest = ClientRef(id: client.id)
            return
        }
        apply(ClientService(context: context).changeStage(client, to: stage), for: client)
    }

    func confirmLost(_ client: Client, reason: LostReason, context: ModelContext) {
        ClientService(context: context).changeStage(client, to: .lost, lostReason: reason)
        lostReasonRequest = nil
    }

    func addedActivity(outcome: StageChangeOutcome, for client: Client) {
        apply(outcome, for: client)
    }

    /// „✓ Zrobione”: history entry, step cleared, client card opened to plan the next one.
    func completeNextStep(of client: Client, context: ModelContext) {
        apply(ClientService(context: context).completeNextStep(client), for: client)
        openClient(client.id)
    }

    func requestDelete(_ client: Client) {
        deletionRequest = ClientRef(id: client.id)
    }

    func delete(_ client: Client, context: ModelContext) {
        if selectedClientID == client.id {
            set(\.isInspectorPresented, false)
            set(\.selectedClientID, nil)
        }
        if lostReasonRequest?.id == client.id { lostReasonRequest = nil }
        if deletionRequest?.id == client.id { deletionRequest = nil }
        if templateMessageRequest?.id == client.id { templateMessageRequest = nil }
        if careMoveRequest?.id == client.id { careMoveRequest = nil }
        ClientService(context: context).delete(client)
    }

    // MARK: Realizacje / Opieka

    /// Menus, buttons and drag & drop all come here. Opieka opens a sheet for the fee first.
    func requestMove(_ client: Client, to engagement: ClientEngagement, context: ModelContext) {
        guard client.engagement != engagement else { return }
        if engagement == .care {
            careMoveRequest = ClientRef(id: client.id)
            return
        }
        apply(EngagementService(context: context).move(client, to: engagement), for: client)
    }

    func confirmCareMove(_ client: Client, monthlyFee: Double?, startDate: Date?, context: ModelContext) {
        apply(EngagementService(context: context).moveToCare(client, monthlyFee: monthlyFee, startDate: startDate), for: client)
        careMoveRequest = nil
    }

    // MARK: Clipboard

    /// ⌘V outside text fields, the menu item and the toolbar button.
    func importFromClipboard() {
        let card = MapsCardParser.parse(ClipboardService.readText())
        if card.isEmpty {
            showToast("W schowku nie ma danych firmy", symbol: "doc.on.clipboard")
        } else {
            mapsImportRequest = MapsImportRequest(card: card)
        }
    }

    func showToast(_ text: String, symbol: String = "info.circle") {
        toast = ToastMessage(text: text, symbol: symbol)
    }

    private func apply(_ outcome: StageChangeOutcome, for client: Client) {
        if outcome.isFirstWin {
            celebration = Celebration(company: client.company, value: client.value, createdPayments: outcome.createdPayments)
        }
    }
}
