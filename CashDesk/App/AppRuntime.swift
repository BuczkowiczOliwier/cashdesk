import Foundation

/// How the app was started. The promo mode exists only in Debug builds.
enum AppRuntime {
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// Launch argument of the promo screenshot generator (Debug only, see `Views/Promo`).
    static let promoArgument = "-CashDeskPromoScreens"

    /// `true` only in a Debug build started with `-CashDeskPromoScreens`: the app then runs on an
    /// in-memory demo database and never opens, backs up or schedules anything for the real one.
    static let isPromo: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains(promoArgument)
        #else
        return false
        #endif
    }()

    /// No launch side effects (backups, notifications, prompts, Dock badge).
    static var isSandboxed: Bool { isRunningTests || isPromo }
}
