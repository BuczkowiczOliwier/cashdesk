import SwiftData
import SwiftUI

/// ⇧⌘D – today's calling queue, one company at a time.
/// Keys: 1–4 outcome, ⌘Z undo (while the toast is visible), Esc leaves a text field.
struct CallModeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismissWindow) private var dismissWindow
    @Query(sort: \Client.company) private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }
    @Query(sort: \MessageTemplate.sortOrder) private var queriedTemplates: [MessageTemplate]
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName
    @AppStorage(AppSettings.Key.callOfferTemplateID) private var offerTemplateID = ""
    @AppStorage(AppSettings.Key.includeSignature) private var includeSignature = true
    @State private var model: CallModeModel
    /// `true` when a prepared model is passed in (Debug promo generator): no Mail, no notifications.
    private let isStaged: Bool

    init(model: CallModeModel? = nil) {
        _model = State(initialValue: model ?? CallModeModel())
        isStaged = model != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if let session = model.session {
                // An empty queue has nothing to skip or finish – just the „all done” state.
                if session.total > 0 {
                    CallTopBar(
                        session: session,
                        clients: clients,
                        reasons: model.reasons,
                        onSkip: skip,
                        onFinish: finish
                    )
                    Divider()
                }
                content(session)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        // Without this the column takes only its content height and macOS centres it in the window.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.windowBackground)
        .overlay(alignment: .bottom) {
            CallUndoToastView(toast: model.toast, onUndo: undo) { id in
                withAnimation(Theme.snappy) { model.dismissToast(id) }
            }
        }
        .onKeyEvent(handleKey)
        .sheet(item: $model.emailRequest) { request in
            if let client = client(request.id) {
                OfferEmailSheet(client: client) { send in
                    model.emailRequest = nil
                    if send { sendOffer(to: client) }
                }
            }
        }
        .task {
            if model.session == nil {
                model.start(with: clients)
            }
        }
        .navigationTitle("Tryb dzwonienia")
    }

    @ViewBuilder
    private func content(_ session: CallSession) -> some View {
        if session.total == 0 {
            EmptyStateView(
                title: "Na dziś wszystko obdzwonione 🎉",
                symbol: "phone.badge.checkmark",
                message: "Nie ma zaplanowanych oddzwonień, zaległych kontaktów ani nowych firm „Do kontaktu”. Dodaj klientów (np. ⌘V z Map) albo wróć jutro.",
                actionTitle: "Zamknij"
            ) {
                dismissWindow(id: SceneID.calling)
            }
        } else if model.showsSummary || session.isFinished {
            CallSummaryView(summary: session.summary, isFinished: session.isFinished) {
                withAnimation(Theme.snappy) { model.start(with: clients) }
            } onContinue: {
                withAnimation(Theme.snappy) { model.showsSummary = false }
            } onClose: {
                dismissWindow(id: SceneID.calling)
            }
        } else if let id = session.current {
            if let client = client(id) {
                VStack(spacing: 0) {
                    ScrollView {
                        CallCard(client: client, reason: model.reasons[id], note: $model.callNote)
                            .padding(Theme.Spacing.l)
                            .id(id)
                            .transition(cardTransition)
                    }
                    Divider()
                    CallOutcomeBar(model: model, onOutcome: { trigger($0) }, onCallBack: { date, note in
                        callBack(client, at: date, note: note)
                    }, onNotInterested: { reason, detail in
                        notInterested(client, reason: reason, detail: detail)
                    })
                }
            } else {
                // Deleted while the session was running.
                Color.clear.onAppear { model.remove(id) }
            }
        }
    }

    private var cardTransition: AnyTransition {
        let forward = model.movesForward
        return .asymmetric(
            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: Keys

    private func handleKey(_ event: NSEvent, _ window: NSWindow) -> Bool {
        if KeyEventMonitor.isEditingText(in: window) {
            // Esc leaves the notes so 1–4 work again.
            if event.keyCode == 53 {
                window.makeFirstResponder(nil)
                return true
            }
            return false
        }
        if KeyEventMonitor.isCommand(event, "z"), model.toast != nil {
            undo()
            return true
        }
        guard KeyEventMonitor.isPlainKey(event), !model.isBusy, !model.showsSummary,
              let key = event.charactersIgnoringModifiers, key.count == 1,
              let outcome = CallOutcome.allCases.first(where: { String($0.key) == key }) else { return false }
        trigger(outcome)
        return true
    }

    // MARK: Outcomes

    private var currentClient: Client? {
        model.session?.current.flatMap(client)
    }

    private func trigger(_ outcome: CallOutcome) {
        guard let client = currentClient else { return }
        switch outcome {
        case .noAnswer:
            let token = service.noAnswer(client, note: model.callNote)
            commit(.noAnswer, token, client)
        case .callBack, .notInterested:
            model.openPanel = outcome
        case .interested:
            if client.email.trimmed.isEmpty {
                model.emailRequest = ClientRef(id: client.id)
            } else {
                sendOffer(to: client)
            }
        }
    }

    private func callBack(_ client: Client, at date: Date, note: String) {
        let combined = [note.trimmed, model.callNote.trimmed].filter { !$0.isEmpty }.joined(separator: "\n")
        let token = service.callBack(client, at: date, note: combined)
        commit(.callBack, token, client)
    }

    private func notInterested(_ client: Client, reason: LostReason, detail: String) {
        let token = service.notInterested(client, reason: reason, detail: detail, note: model.callNote)
        commit(.notInterested, token, client)
    }

    /// Uses the template chosen in Ustawienia → Dzwonienie (or the first „Oferta”) with the signature.
    private func sendOffer(to client: Client) {
        let templates = queriedTemplates.alive
        let template = templates.first { $0.id.uuidString == offerTemplateID }
            ?? templates.first { $0.kind == .offer }
        let message: ComposedMessage
        if let template {
            message = MessageService(context: context).compose(template, for: client, myName: ownerName)
        } else {
            let templateContext = TemplateContext(client: client, myName: ownerName)
            let body = DefaultContent.templates.first { $0.kind == .offer }?.body ?? ""
            message = ComposedMessage(
                recipient: client.email.trimmed,
                subject: TemplateRenderer.subject(for: templateContext),
                body: TemplateRenderer.render(body, with: templateContext)
            )
        }
        if !isStaged {
            MailComposer.openInMail(message, signature: includeSignature ? SignatureStore.load() : nil)
        }
        let token = service.interested(client, offerName: template?.name ?? "Oferta", note: model.callNote)
        commit(.interested, token, client)
    }

    private func commit(_ outcome: CallOutcome, _ token: CallUndoToken, _ client: Client) {
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) {
            model.record(outcome, token: token, company: client.company)
        }
        try? context.save()
        refreshReminders()
    }

    private func skip() {
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) { model.skip() }
    }

    private func finish() {
        if model.session?.results.isEmpty ?? true {
            dismissWindow(id: SceneID.calling)
        } else {
            withAnimation(Theme.snappy) { model.finish() }
        }
    }

    private func undo() {
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) {
            guard let result = model.undoLast(), let client = client(result.clientID) else { return }
            service.undo(result.undo, on: client)
        }
        refreshReminders()
    }

    private var service: CallOutcomeService { CallOutcomeService(context: context) }

    private func refreshReminders() {
        guard !isStaged else { return }
        NotificationService.shared.reschedule(clients: clients)
    }

    private func client(_ id: UUID) -> Client? {
        clients.first { $0.id == id }
    }
}

// MARK: - Top bar

private struct CallTopBar: View {
    let session: CallSession
    let clients: [Client]
    let reasons: [UUID: CallQueueEntry.Reason]
    let onSkip: () -> Void
    let onFinish: () -> Void
    @State private var showsQueue = false

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Image(systemName: "phone.connection.fill")
                .font(.title2)
                .foregroundStyle(Theme.brand)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                    Text("\(session.position) / \(session.total)")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("dzisiejsza kolejka")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: session.progress)
                    .progressViewStyle(.linear)
                    .tint(Theme.brand)
                    .frame(width: 220)
                    .animation(Theme.snappy, value: session.progress)
            }
            Spacer(minLength: Theme.Spacing.s)
            Button {
                showsQueue.toggle()
            } label: {
                Label("Kolejka", systemImage: "list.bullet")
            }
            .popover(isPresented: $showsQueue, arrowEdge: .bottom) {
                CallQueueList(session: session, clients: clients, reasons: reasons)
            }
            .help("Pokaż całą kolejkę")
            Button(action: onSkip) {
                Label("Pomiń", systemImage: "forward")
            }
            .disabled(session.pending.count < 2)
            .help("Zostaw tę firmę na koniec kolejki")
            Button(action: onFinish) {
                Label("Zakończ", systemImage: "stop.circle")
            }
            .help("Zakończ sesję i pokaż podsumowanie")
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.s)
    }
}

private struct CallQueueList: View {
    let session: CallSession
    let clients: [Client]
    let reasons: [UUID: CallQueueEntry.Reason]

    var body: some View {
        let byID = Dictionary(clients.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(session.results.enumerated()), id: \.offset) { _, result in
                    row(company: byID[result.clientID]?.company ?? "—", detail: result.outcome.title,
                        symbol: result.outcome.symbol, isDone: true, isCurrent: false)
                }
                ForEach(Array(session.pending.enumerated()), id: \.element) { index, id in
                    row(company: byID[id]?.company ?? "—",
                        detail: reasons[id].map { CallQueueService.label(for: $0) } ?? "",
                        symbol: index == 0 ? "phone.fill" : "circle", isDone: false, isCurrent: index == 0)
                }
            }
            .padding(Theme.Spacing.s)
        }
        .frame(width: 340, height: 380)
    }

    private func row(company: String, detail: String, symbol: String, isDone: Bool, isCurrent: Bool) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            Image(systemName: symbol)
                .foregroundStyle(isCurrent ? Theme.brandText : (isDone ? Color.secondary : Color.secondary.opacity(0.6)))
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(company)
                    .font(.callout.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isDone ? .secondary : .primary)
                    .strikethrough(isDone, color: .secondary)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(isCurrent ? Theme.brandSoft : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
    }
}

// MARK: - Toast

private struct CallUndoToastView: View {
    let toast: CallUndoToast?
    let onUndo: () -> Void
    let onExpire: (UUID) -> Void

    var body: some View {
        ZStack {
            if let toast {
                HStack(spacing: Theme.Spacing.s) {
                    Image(systemName: toast.outcome.symbol)
                        .foregroundStyle(Theme.brandText)
                    Text("\(toast.outcome.title) · \(toast.company)")
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                    Button(action: onUndo) {
                        HStack(spacing: 4) {
                            Text("Cofnij")
                            Text("⌘Z").font(.caption).opacity(0.7)
                        }
                    }
                    .buttonStyle(.brandSoft)
                }
                .padding(.leading, Theme.Spacing.m)
                .padding(.trailing, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xs)
                .background(.regularMaterial, in: Capsule())
                .overlay { Capsule().strokeBorder(Theme.cardBorder, lineWidth: 1) }
                .shadow(color: .black.opacity(0.15), radius: 12, y: 5)
                .padding(.bottom, 130)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast.id) {
                    try? await Task.sleep(for: .seconds(5))
                    onExpire(toast.id)
                }
            }
        }
        .animation(Theme.snappy, value: toast)
    }
}

// MARK: - Summary

private struct CallSummaryView: View {
    let summary: CallSession.Summary
    let isFinished: Bool
    let onRestart: () -> Void
    let onContinue: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            Image(systemName: isFinished ? "checkmark.seal.fill" : "flag.checkered")
                .font(.system(size: 48))
                .foregroundStyle(Theme.brand)
            VStack(spacing: Theme.Spacing.xxs) {
                Text(isFinished ? "Kolejka obdzwoniona!" : "Podsumowanie sesji")
                    .font(.largeTitle.weight(.bold))
                Text("\(summary.calls) \(PolishPlural.form(summary.calls, one: "telefon", few: "telefony", many: "telefonów"))")
                    .font(.title3)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: Theme.Spacing.m) {
                tile("Zainteresowani", summary.interested, CallOutcome.interested, Theme.paid)
                tile("Do oddzwonienia", summary.callBack, CallOutcome.callBack, Theme.today)
                tile("Nie odebrali", summary.noAnswer, CallOutcome.noAnswer, Theme.upcoming)
                tile("Przegrani", summary.notInterested, CallOutcome.notInterested, PipelineStage.lost.color)
            }
            .frame(maxWidth: 720)
            HStack(spacing: Theme.Spacing.s) {
                if !isFinished {
                    Button("Wróć do kolejki", action: onContinue)
                }
                Button("Nowa sesja", action: onRestart)
                Button("Zamknij", action: onClose)
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func tile(_ title: String, _ count: Int, _ outcome: CallOutcome, _ tint: Color) -> some View {
        VStack(spacing: Theme.Spacing.xs) {
            Image(systemName: outcome.symbol)
                .font(.title2)
                .foregroundStyle(tint)
            Text("\(count)")
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .monospacedDigit()
            Text(title)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

// MARK: - E-mail before the offer

/// „Zainteresowany” without an e-mail address: ask for it first.
private struct OfferEmailSheet: View {
    @Bindable var client: Client
    let onDone: (_ send: Bool) -> Void
    @State private var email = ""
    @FocusState private var isFocused: Bool

    private var isValid: Bool {
        let value = email.trimmed
        return value.contains("@") && value.contains(".") && !value.contains(" ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label("Na jaki adres wysłać ofertę?", systemImage: "envelope.badge")
                .font(.title3.weight(.semibold))
            Text(client.company)
                .foregroundStyle(.secondary)
            TextField("E-mail", text: $email, prompt: Text("biuro@firma.pl"))
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("Anuluj") { onDone(false) }
                    .keyboardShortcut(.cancelAction)
                Button("Zapisz i wyślij ofertę", action: save)
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 400)
        .onAppear { isFocused = true }
    }

    private func save() {
        guard isValid else { return }
        client.email = email.trimmed
        onDone(true)
    }
}
