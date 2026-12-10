import Foundation
import SwiftData

enum ModelContainerFactory {
    static let modelTypes: [any PersistentModel.Type] = [
        Client.self, Activity.self, Payment.self, MessageTemplate.self, Package.self, Attachment.self
    ]

    static var schema: Schema { Schema(modelTypes) }

    /// The on-disk store used by the app (Application Support inside the sandbox container).
    static func makeAppContainer() -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema))
        } catch {
            // A store that cannot be opened is unrecoverable for a single-store app.
            fatalError("Nie udało się otworzyć bazy danych: \(error)")
        }
    }

    static func makeInMemoryContainer() -> ModelContainer {
        do {
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Nie udało się utworzyć bazy w pamięci: \(error)")
        }
    }
}
