import AppKit

/// Number of overdue + today's follow-ups on the Dock icon.
enum DockBadgeService {
    static func update(dueCount: Int) {
        NSApp?.dockTile.badgeLabel = dueCount > 0 ? "\(dueCount)" : nil
    }
}
