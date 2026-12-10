// Minimal in-memory stand-in for the SwiftData API surface used by CashDesk's services.
import Foundation

public protocol PersistentModel: AnyObject {}

public struct Schema {
    public init(_ types: [any PersistentModel.Type]) {}
}

public struct ModelConfiguration {
    public init(schema: Schema? = nil, isStoredInMemoryOnly: Bool = false) {}
}

public struct FetchDescriptor<T: PersistentModel> {
    public init() {}
}

public final class ModelContainer {
    public let mainContext = ModelContext()
    public init(for schema: Schema, configurations: ModelConfiguration...) throws {}
}

public protocol CascadingModel: PersistentModel {
    var cascadedChildren: [any PersistentModel] { get }
}

public final class ModelContext {
    /// Strong references in insertion order (identity-based, like a real context's registered models).
    private var objects: [AnyObject] = []
    public init() {}
    public init(_ container: ModelContainer) {}

    public func insert<T: PersistentModel>(_ model: T) {
        if !objects.contains(where: { $0 === model }) { objects.append(model) }
    }

    public func delete<T: PersistentModel>(_ model: T) {
        if let cascading = model as? CascadingModel {
            let children = cascading.cascadedChildren
            objects.removeAll { object in children.contains { $0 === object } }
        }
        objects.removeAll { $0 === model }
    }

    public func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [T] {
        objects.compactMap { $0 as? T }
    }

    public func save() throws {}
}
