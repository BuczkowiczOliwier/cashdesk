import SwiftData
import SwiftUI

/// Asked when a client is moved to „Przegrany”.
struct LostReasonSheet: View {
    let client: Client
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @State private var reason: LostReason = .tooExpensive

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(PipelineStage.lost.color)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dlaczego nie wyszło?")
                        .font(.title3.weight(.semibold))
                    Text(client.company)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Theme.Spacing.xs) {
                ForEach(LostReason.allCases) { option in
                    ReasonTile(reason: option, isSelected: option == reason) { reason = option }
                }
            }

            Text("Powód trafi do historii i statystyk – pomoże dopracować ofertę.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Anuluj") {
                    appState.lostReasonRequest = nil
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("Oznacz jako przegrany") {
                    withAnimation(Theme.snappy) { appState.confirmLost(client, reason: reason, context: context) }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(PipelineStage.lost.color)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Theme.Spacing.l)
        .frame(width: 420)
    }
}

private struct ReasonTile: View {
    let reason: LostReason
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: reason.symbol)
                    .frame(width: 18)
                Text(reason.title)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.callout.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? PipelineStage.lost.color : .primary)
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, Theme.Spacing.xs)
            .background(isSelected ? PipelineStage.lost.color.opacity(0.1) : Theme.subtleFill,
                        in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .strokeBorder(isSelected ? PipelineStage.lost.color.opacity(0.5) : .clear, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
