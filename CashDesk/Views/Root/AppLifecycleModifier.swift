import AppKit
import SwiftData
import SwiftUI

/// Launch tasks and keeping the outside world in sync with the data:
/// default content, daily backup, notification schedule, Dock badge and the app theme.
struct AppLifecycleModifier: ViewModifier {
    let clients: [Client]

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @AppStorage(AppSettings.Key.theme) private var themeRaw = AppTheme.system.rawValue
    @AppStorage(AppSettings.Key.morningHour) private var morningHour = AppSettings.Default.morningHour
    @AppStorage(AppSettings.Key.morningMinute) private var morningMinute = AppSettings.Default.morningMinute
    @AppStorage(AppSettings.Key.didSeedDefaults) private var didSeedDefaults = false
    @AppStorage(AppSettings.Key.didAskForNotifications) private var didAskForNotifications = false

    func body(content: Content) -> some View {
        content
            .task {
                launch()
            }
            .onChange(of: TaskService.scheduleSignature(for: clients)) {
                refreshReminders()
            }
            .onChange(of: morningHour) { refreshReminders() }
            .onChange(of: morningMinute) { refreshReminders() }
            .onChange(of: themeRaw) { applyTheme() }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                refreshReminders()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                refreshReminders()
            }
    }

    /// Unit tests run inside the app; they must not trigger prompts, backups or notifications.
    /// The Debug promo generator runs on demo data and must not touch backups or notifications either.
    private var isRunningTests: Bool {
        AppRuntime.isSandboxed
    }

    private func launch() {
        guard !isRunningTests else { return }
        applyTheme()
        if !didSeedDefaults {
            DefaultContent.seedIfNeeded(in: context)
            didSeedDefaults = true
        }
        do {
            try BackupService(context: context).performDailyBackupIfNeeded()
        } catch {
            // A failed automatic backup must never block the app; the user can export manually.
            Log.app.error("Daily backup failed: \(error.localizedDescription, privacy: .public)")
        }
        refreshReminders()
        if !didAskForNotifications {
            didAskForNotifications = true
            appState.isNotificationPromptPresented = true
        }
    }

    private func refreshReminders() {
        guard !isRunningTests else { return }
        NotificationService.shared.reschedule(clients: clients, morning: (morningHour, morningMinute))
        DockBadgeService.update(dueCount: TaskService.sections(for: clients).dueCount)
    }

    private func applyTheme() {
        let theme = AppTheme(rawValue: themeRaw) ?? .system
        // NSApp.appearance covers every window, including Settings and the menu bar panel.
        NSApp?.appearance = switch theme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}
