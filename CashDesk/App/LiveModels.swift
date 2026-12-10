import SwiftData

extension Array where Element: PersistentModel {
    /// Drops models that were deleted but are still in a `@Query` result for one more render.
    /// Reading a property of such a model crashes SwiftData, so every query result goes through here.
    /// (`modelContext` is checked first: it is safe to read even on a detached model.)
    var alive: [Element] {
        filter { $0.modelContext != nil && !$0.isDeleted }
    }
}
