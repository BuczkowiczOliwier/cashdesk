import CoreTransferable
import Foundation

/// Drag & drop payload: just the client's UUID (as plain text, so no custom UTType is needed).
struct ClientTransfer: Transferable, Equatable {
    let id: UUID

    struct InvalidPayload: Error {}

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { transfer in
            transfer.id.uuidString
        } importing: { string in
            guard let id = UUID(uuidString: string) else { throw InvalidPayload() }
            return ClientTransfer(id: id)
        }
    }
}
