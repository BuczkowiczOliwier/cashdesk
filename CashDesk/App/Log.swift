import os

/// Unified logging (visible in Console.app under the app's subsystem).
enum Log {
    static let app = Logger(subsystem: "pl.cashdesk.app", category: "app")
}
