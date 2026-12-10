import Foundation
import SwiftData

/// In-memory store filled with the sample data – used by every `#Preview`.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let container = ModelContainerFactory.makeInMemoryContainer()
        DefaultContent.seedIfNeeded(in: container.mainContext)
        SampleDataService(context: container.mainContext).load()
        return container
    }()

    static var clients: [Client] {
        container.mainContext.fetchAll(Client.self).sorted { $0.company < $1.company }
    }

    static var sampleClient: Client {
        clients.first { $0.stage == .inProgress } ?? Client(company: "Hotel „Bieszczadzki Zakątek”")
    }
}
