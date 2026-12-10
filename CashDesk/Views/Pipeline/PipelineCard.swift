import SwiftUI

/// A client card on the kanban board.
struct PipelineCard: View {
    let client: Client
    @Environment(AppState.self) private var appState
    @State private var isHovering = false

    var body: some View {
        let isSelected = appState.selectedClientID == client.id && appState.isInspectorPresented
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .top, spacing: Theme.Spacing.xs) {
                AvatarView(name: client.company, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(client.company)
                        .font(.callout.weight(.semibold))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !client.subtitle.isEmpty {
                        Text(client.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    if client.engagement != .prospect {
                        EngagementBadge(engagement: client.engagement, compact: true)
                            .padding(.top, 2)
                    }
                }
            }

            HStack(spacing: Theme.Spacing.xs) {
                Text(client.value > 0 ? Formatters.currency(client.value) : "—")
                    .font(.callout.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(client.value > 0 ? Color.primary : Color.secondary)
                if !client.attachments.isEmpty {
                    Label("\(client.attachments.count)", systemImage: "paperclip")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                        .help("Załączniki: \(client.attachments.count)")
                }
                Spacer(minLength: 4)
                statusBadge
            }
        }
        .padding(Theme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                .strokeBorder(isSelected ? Theme.brand : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
        }
        .shadow(color: .black.opacity(isHovering ? 0.12 : 0.04), radius: isHovering ? 8 : 3, y: isHovering ? 3 : 1)
        .offset(y: isHovering ? -1 : 0)
        .animation(.snappy(duration: 0.18), value: isHovering)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .onHover { isHovering = $0 }
        .onTapGesture { appState.openClient(client.id) }
        .contextMenu { ClientActionsMenu(client: client) }
        .help(client.nextAction.isEmpty ? client.company : "\(client.company)\nNastępny krok: \(client.nextAction)")
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Otwiera kartę klienta. Przeciągnij, aby zmienić etap.")
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch client.stage {
        case .inProgress, .done:
            let progress = PipelineBoard.paymentProgress(for: client)
            TintedBadge(
                text: progress.title,
                symbol: progress == .paid ? "checkmark.circle.fill" : "banknote",
                tint: progress == .paid ? Theme.paid : (progress == .noPlan ? Theme.upcoming : Theme.today)
            )
        case .lost:
            if let reason = client.lostReason {
                TintedBadge(text: reason.title, tint: PipelineStage.lost.color)
            }
        default:
            if let date = client.nextDate {
                DateBadge(date: date)
            } else {
                TintedBadge(text: "Brak kroku", symbol: "calendar.badge.exclamationmark", tint: Theme.upcoming)
            }
        }
    }
}
