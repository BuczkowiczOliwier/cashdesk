import SwiftUI

/// The company on screen: big phone number, website, address, notes, arguments and recent history.
struct CallCard: View {
    @Bindable var client: Client
    let reason: CallQueueEntry.Reason?
    @Binding var note: String
    @AppStorage(AppSettings.Key.callScript) private var callScript = AppSettings.Default.callScript
    @AppStorage(AppSettings.Key.ownerName) private var ownerName = AppSettings.Default.ownerName
    @State private var didCopy = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            header
            phoneBlock
            links
            HStack(alignment: .top, spacing: Theme.Spacing.l) {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    block("Notatka z tej rozmowy", symbol: "text.bubble") {
                        TextField("Co ustaliliście? Trafi do historii po wybraniu wyniku.", text: $note, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(2...4)
                    }
                    block("Notatki o firmie", symbol: "note.text") {
                        NotesEditor(text: $client.notes)
                    }
                    if !client.sortedActivities.isEmpty {
                        block("Ostatnie wpisy", symbol: "clock.arrow.circlepath") {
                            RecentHistory(activities: Array(client.sortedActivities.prefix(3)))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    block("Argumenty sprzedażowe", symbol: "lightbulb") {
                        Text(TemplateRenderer.render(callScript, with: TemplateContext(client: client, myName: ownerName)))
                            .font(.callout)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    block("Dla tej firmy", symbol: "target") {
                        NotesEditor(text: $client.salesPitch, placeholder: "Argumenty tylko dla tego klienta, np. brak wersji na telefon")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .frame(maxWidth: 1100, alignment: .topLeading)
        .frame(maxWidth: .infinity)
        .onChange(of: client.notes) { client.touchIfStale() }
        .onChange(of: client.salesPitch) { client.touchIfStale() }
    }

    // MARK: Parts

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            AvatarView(name: client.company, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text(client.company)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                let details = [client.industry, client.city].filter { !$0.trimmed.isEmpty }
                if !details.isEmpty {
                    Text(details.joined(separator: " · "))
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                HStack(spacing: Theme.Spacing.xs) {
                    StageBadge(stage: client.stage)
                    if let reason {
                        TintedBadge(text: CallQueueService.label(for: reason), symbol: symbol(for: reason), tint: tint(for: reason))
                    }
                    if client.callAttempts > 0 {
                        TintedBadge(text: "Próba \(client.callAttempts + 1)", symbol: "arrow.clockwise", tint: Theme.upcoming)
                            .monospacedDigit()
                            .help("Nieodebrane połączenia: \(client.callAttempts)")
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var phoneBlock: some View {
        HStack(spacing: Theme.Spacing.m) {
            if client.phone.trimmed.isEmpty {
                Image(systemName: "phone.badge.plus")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                TextField("Numer telefonu", text: $client.phone, prompt: Text("Brak numeru – wpisz, np. 600 100 200"))
                    .textFieldStyle(.roundedBorder)
                    .font(.title2)
                    .frame(maxWidth: 420)
            } else {
                Button {
                    SystemActions.call(client.phone)
                } label: {
                    Text(client.phone)
                        .font(.system(size: 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .buttonStyle(.plain)
                .help("Zadzwoń przez iPhone’a / FaceTime")
                .accessibilityLabel("Numer telefonu \(client.phone). Zadzwoń.")

                Spacer(minLength: Theme.Spacing.s)

                Button {
                    SystemActions.call(client.phone)
                } label: {
                    Label("Zadzwoń", systemImage: "phone.fill")
                        .font(.title3.weight(.semibold))
                        .padding(.horizontal, Theme.Spacing.xs)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.brand)
                .help("Otwiera połączenie (tel:) – iPhone lub FaceTime")

                Button {
                    SystemActions.copy(client.phone)
                    didCopy = true
                } label: {
                    Label(didCopy ? "Skopiowano" : "Kopiuj", systemImage: didCopy ? "checkmark" : "doc.on.doc")
                        .font(.title3.weight(.medium))
                        .padding(.vertical, 4)
                }
                .buttonStyle(.brandSoft)
                .task(id: didCopy) {
                    guard didCopy else { return }
                    try? await Task.sleep(for: .seconds(1.5))
                    didCopy = false
                }
            }
        }
        .padding(Theme.Spacing.m)
        .background(Theme.brandSoft, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(Theme.brand.opacity(0.35), lineWidth: 1)
        }
    }

    private var links: some View {
        FlowLayout(spacing: Theme.Spacing.m, lineSpacing: Theme.Spacing.xs) {
            if let url = SystemActions.websiteURL(client.website) {
                Link(destination: url) {
                    Label(client.website, systemImage: "safari")
                }
                .help("Otwórz stronę firmy")
            } else {
                Label("Brak strony www", systemImage: "safari")
                    .foregroundStyle(Theme.today)
                    .help("Brak strony – dobry argument do rozmowy")
            }
            if !client.address.trimmed.isEmpty {
                Label(client.address, systemImage: "mappin.and.ellipse")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if let maps = URL(string: client.mapsURL.trimmed), maps.scheme != nil {
                Link(destination: maps) {
                    Label("Mapa", systemImage: "map")
                }
            }
            if !client.email.trimmed.isEmpty {
                Label(client.email, systemImage: "envelope")
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .font(.callout)
    }

    private func block<Content: View>(_ title: String, symbol: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func symbol(for reason: CallQueueEntry.Reason) -> String {
        switch reason {
        case .callback: "phone.arrow.up.right"
        case .followUp: "calendar"
        case .new: "sparkles"
        }
    }

    private func tint(for reason: CallQueueEntry.Reason) -> Color {
        switch reason {
        case .callback: Theme.today
        case .followUp(let date): Calendar.current.isDateInToday(date) ? Theme.upcoming : Theme.overdue
        case .new: Theme.brandText
        }
    }
}

private struct RecentHistory: View {
    let activities: [Activity]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ForEach(activities) { activity in
                HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                    Image(systemName: activity.type.symbol)
                        .font(.caption)
                        .foregroundStyle(activity.isSystem ? Color.secondary : Theme.brandText)
                        .frame(width: 16)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Formatters.relativeDateTime(activity.date))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text(activity.text)
                            .font(.callout)
                            .lineLimit(3)
                    }
                }
            }
        }
    }
}

// MARK: - Outcome buttons

/// Four big buttons (keys 1–4). „Oddzwonić” and „Nie zainteresowany” open a popover first.
struct CallOutcomeBar: View {
    @Bindable var model: CallModeModel
    let onOutcome: (CallOutcome) -> Void
    let onCallBack: (Date, String) -> Void
    let onNotInterested: (LostReason, String) -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            ForEach(CallOutcome.allCases) { outcome in
                OutcomeButton(outcome: outcome) { onOutcome(outcome) }
                    .popover(isPresented: panelBinding(outcome), arrowEdge: .top) {
                        switch outcome {
                        case .callBack:
                            CallbackPanel(onCancel: { model.openPanel = nil }, onConfirm: onCallBack)
                        case .notInterested:
                            NotInterestedPanel(onCancel: { model.openPanel = nil }, onConfirm: onNotInterested)
                        case .noAnswer, .interested:
                            EmptyView()
                        }
                    }
            }
        }
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.m)
        .background(.bar)
    }

    private func panelBinding(_ outcome: CallOutcome) -> Binding<Bool> {
        Binding(
            get: { model.openPanel == outcome },
            set: { isOpen in
                if !isOpen, model.openPanel == outcome { model.openPanel = nil }
            }
        )
    }
}

extension CallOutcome {
    var tint: Color {
        switch self {
        case .noAnswer: Theme.upcoming
        case .callBack: Theme.today
        case .interested: Theme.paid
        case .notInterested: PipelineStage.lost.color
        }
    }

    var hint: String {
        switch self {
        case .noAnswer: "Kolejna próba w następny dzień roboczy"
        case .callBack: "Wybierz godzinę – przypomnę"
        case .interested: "Otwiera ofertę w Mailu"
        case .notInterested: "Podaj powód – trafi do statystyk"
        }
    }
}

private struct OutcomeButton: View {
    let outcome: CallOutcome
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: outcome.symbol)
                        .font(.title2.weight(.semibold))
                    Text(outcome.title)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                HStack(spacing: 6) {
                    Text(String(outcome.key))
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .frame(width: 18, height: 18)
                        .background(outcome.tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    Text(outcome.hint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(outcome.tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Spacing.s)
            .padding(.horizontal, Theme.Spacing.xs)
            .background(outcome.tint.opacity(isHovering ? 0.16 : 0.09),
                        in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .strokeBorder(outcome.tint.opacity(isHovering ? 0.6 : 0.3), lineWidth: 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("\(outcome.title) (klawisz \(outcome.key))")
        .accessibilityLabel(outcome.title)
        .accessibilityHint(outcome.hint)
    }
}

/// „Oddzwonić”: quick times, own date and time, short note.
struct CallbackPanel: View {
    let onCancel: () -> Void
    let onConfirm: (Date, String) -> Void
    @State private var date = CallbackPreset.tomorrow10.date() ?? .now
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Kiedy oddzwonić?")
                .font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.Spacing.xs) {
                ForEach(CallbackPreset.allCases) { preset in
                    let value = preset.date()
                    Button {
                        if let value { onConfirm(value, note) }
                    } label: {
                        VStack(spacing: 1) {
                            Text(preset.title)
                                .font(.callout.weight(.semibold))
                                .lineLimit(1)
                            Text(value.map { Formatters.relativeDateTime($0) } ?? "już po 16:00")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Theme.subtleFill, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(value == nil)
                }
            }
            Divider()
            DatePicker("Własny termin", selection: $date, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.field)
                .environment(\.locale, Formatters.locale)
            TextField("Krótka notatka (opcjonalnie)", text: $note)
                .textFieldStyle(.roundedBorder)
                .onSubmit { onConfirm(date, note) }
            HStack {
                Button("Anuluj", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Zaplanuj") { onConfirm(date, note) }
                    .buttonStyle(.brand)
                    .keyboardShortcut(.defaultAction)
            }
            Text("Dostaniesz powiadomienie o wybranej godzinie.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(Theme.Spacing.m)
        .frame(width: 360)
    }
}

/// „Nie zainteresowany”: reason (and the text for „Inny…”).
struct NotInterestedPanel: View {
    let onCancel: () -> Void
    let onConfirm: (LostReason, String) -> Void
    @State private var reason: LostReason = .noNeed
    @State private var detail = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Dlaczego nie?")
                .font(.headline)
            VStack(spacing: 4) {
                ForEach(CallOutcome.notInterestedReasons) { option in
                    Button {
                        reason = option
                        if option != .other { onConfirm(option, "") }
                    } label: {
                        HStack(spacing: Theme.Spacing.xs) {
                            Image(systemName: option.symbol)
                                .frame(width: 18)
                            Text(option.callTitle)
                            Spacer(minLength: 0)
                        }
                        .font(.callout.weight(option == reason ? .semibold : .regular))
                        .padding(.horizontal, Theme.Spacing.s)
                        .padding(.vertical, 6)
                        .background(option == reason && option == .other ? PipelineStage.lost.color.opacity(0.1) : Theme.subtleFill,
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            if reason == .other {
                TextField("Powód", text: $detail, prompt: Text("Np. zamyka firmę"))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { onConfirm(.other, detail) }
                HStack {
                    Button("Anuluj", action: onCancel)
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Oznacz jako przegrany") { onConfirm(.other, detail) }
                        .buttonStyle(.borderedProminent)
                        .tint(PipelineStage.lost.color)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(Theme.Spacing.m)
        .frame(width: 300)
        .animation(Theme.snappy, value: reason)
    }
}
