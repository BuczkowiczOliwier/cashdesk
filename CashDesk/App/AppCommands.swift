import SwiftUI

/// Menu bar commands with the keyboard shortcuts from the spec.
struct AppCommands: Commands {
    let appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("O aplikacji CashDesk") {
                openWindow(id: SceneID.about)
            }
        }

        CommandGroup(replacing: .newItem) {
            Button("Nowy klient…") {
                openWindow(id: SceneID.main)
                appState.showQuickAdd()
            }
            .keyboardShortcut("n", modifiers: .command)

            // ⌘V itself is handled in the main window (only outside text fields), so the menu
            // item has no key equivalent – Edit → Paste keeps working everywhere.
            Button("Nowy klient ze schowka (⌘V)") {
                openWindow(id: SceneID.main)
                appState.importFromClipboard()
            }
        }

        CommandMenu("Klient") {
            Button("Rozpocznij dzwonienie") {
                openWindow(id: SceneID.calling)
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])

            Divider()

            Button("Szukaj klientów") {
                appState.focusSearch()
            }
            .keyboardShortcut("f", modifiers: .command)

            Divider()

            Button("Zapisz wpis w historii") {
                appState.saveActivityRequest += 1
            }
            .keyboardShortcut(.return, modifiers: .command)
            .disabled(!appState.isInspectorPresented)

            Button(appState.isInspectorPresented ? "Ukryj kartę klienta" : "Pokaż kartę klienta") {
                withAnimation(Theme.snappy) { appState.isInspectorPresented.toggle() }
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
        }

        CommandGroup(before: .sidebar) {
            ForEach(SidebarItem.main + SidebarItem.myClients) { item in
                Button(item.title) {
                    appState.select(item)
                }
                .keyboardShortcut(item.shortcut, modifiers: .command)
            }
            Divider()
        }
    }
}
