import Foundation
import Observation

/// „Cofnij” toast after an outcome (≈5 s, ⌘Z).
struct CallUndoToast: Identifiable, Equatable {
    let id = UUID()
    let company: String
    let outcome: CallOutcome
}

/// UI state of the calling window. The rules live in `CallQueueService`, `CallSession`
/// and `CallOutcomeService`; this type only remembers what is on screen.
@Observable
final class CallModeModel {
    private(set) var session: CallSession?
    private(set) var reasons: [UUID: CallQueueEntry.Reason] = [:]
    /// Note about the current call – goes into the history entry, then is cleared.
    var callNote = ""
    var toast: CallUndoToast?
    var showsSummary = false
    /// The outcome whose popover is open (2 – Oddzwonić, 4 – Nie zainteresowany).
    var openPanel: CallOutcome?
    /// Client waiting for an e-mail address before the offer goes out.
    var emailRequest: ClientRef?
    /// `false` right after „Cofnij”, so the card slides back in from the left.
    private(set) var movesForward = true

    var isBusy: Bool { openPanel != nil || emailRequest != nil }

    func start(with clients: [Client], now: Date = .now) {
        let queue = CallQueueService.queue(for: clients, now: now)
        reasons = Dictionary(queue.map { ($0.clientID, $0.reason) }, uniquingKeysWith: { first, _ in first })
        session = CallSession(queue: queue.map(\.clientID))
        callNote = ""
        toast = nil
        showsSummary = false
        openPanel = nil
        emailRequest = nil
        movesForward = true
    }

    func record(_ outcome: CallOutcome, token: CallUndoToken, company: String) {
        movesForward = true
        session?.record(outcome, undo: token)
        callNote = ""
        openPanel = nil
        toast = CallUndoToast(company: company, outcome: outcome)
    }

    func skip() {
        movesForward = true
        callNote = ""
        session?.skip()
    }

    func remove(_ id: UUID) {
        session?.remove(id)
    }

    /// Returns the result to revert; the caller restores the client with `CallOutcomeService`.
    func undoLast() -> CallSession.Result? {
        movesForward = false
        toast = nil
        showsSummary = false
        return session?.undoLast()
    }

    func finish() {
        openPanel = nil
        showsSummary = true
    }

    func dismissToast(_ id: UUID) {
        if toast?.id == id { toast = nil }
    }
}
