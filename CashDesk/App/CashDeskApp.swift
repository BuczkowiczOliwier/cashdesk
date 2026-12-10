import SwiftData
import SwiftUI

enum SceneID {
    static let main = "main"
    static let about = "about"
    static let calling = "calling"
}

@main
struct CashDeskApp: App {
    @State private var appState = AppState()
    private let container: ModelContainer

    init() {
        container = Self.makeContainer()
        if !AppRuntime.isSandboxed {
            NotificationService.shared.registerAsDelegate()
        }
    }

    /// Unit tests get an empty in-memory store; the Debug promo generator an in-memory demo store.
    /// Neither ever opens the real database.
    private static func makeContainer() -> ModelContainer {
        if AppRuntime.isRunningTests { return ModelContainerFactory.makeInMemoryContainer() }
        #if DEBUG
        if AppRuntime.isPromo { return PromoDemoData.makeContainer() }
        #endif
        return ModelContainerFactory.makeAppContainer()
    }

    private var callModeView: CallModeView {
        #if DEBUG
        CallModeView(model: PromoMode.callModel)
        #else
        CallModeView()
        #endif
    }

    var body: some Scene {
        // A single main window: CashDesk is a one-database, one-window app (like Things or Mail's viewer).
        Window("CashDesk", id: SceneID.main) {
            ContentView()
                .environment(appState)
                .frame(minWidth: 980, minHeight: 620)
        }
        .modelContainer(container)
        .defaultSize(width: 1320, height: 840)
        .commands {
            AppCommands(appState: appState)
        }

        Settings {
            SettingsView()
                .environment(appState)
        }
        .modelContainer(container)

        // A separate window: it can sit on the second screen during calls and never touches
        // the split view of the main window.
        Window("Tryb dzwonienia", id: SceneID.calling) {
            callModeView
                .environment(appState)
                .frame(minWidth: 820, minHeight: 680)
        }
        .modelContainer(container)
        .defaultSize(width: 1040, height: 820)
        .windowResizability(.contentMinSize)

        Window("O aplikacji CashDesk", id: SceneID.about) {
            AboutView()
        }
        .windowResizability(.contentMinSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)

        MenuBarExtra {
            MenuBarContent()
                .environment(appState)
                .modelContainer(container)
        } label: {
            Image("MenuBarIcon")
                .accessibilityLabel("CashDesk")
        }
        .menuBarExtraStyle(.window)
    }
}
