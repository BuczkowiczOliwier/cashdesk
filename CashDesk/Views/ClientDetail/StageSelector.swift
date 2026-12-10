import SwiftData
import SwiftUI

/// Coloured bar of all stages; the current one is filled, reached ones are tinted.
struct StageSelector: View {
    let client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack {
                Text("Etap")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                StageBadge(stage: client.stage)
                Text("szansa \(Formatters.percent(client.stage.probability))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 3) {
                ForEach(PipelineStage.allCases) { stage in
                    StageSegment(stage: stage, isCurrent: stage == client.stage, isReached: client.reachedStages.contains(stage)) {
                        withAnimation(Theme.snappy) {
                            appState.requestStageChange(client, to: stage, context: context)
                        }
                    }
                }
            }
        }
    }
}

private struct StageSegment: View {
    let stage: PipelineStage
    let isCurrent: Bool
    let isReached: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(fill)
                .frame(height: isCurrent ? 12 : 8)
                .overlay {
                    if isCurrent {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                    }
                }
                .frame(height: 14)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(stage.title)
        .accessibilityLabel(stage.title)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Zmień etap na \(stage.title)")
    }

    private var fill: Color {
        if isCurrent { return stage.color }
        if isHovering { return stage.color.opacity(0.6) }
        return isReached ? stage.color.opacity(0.3) : Color.primary.opacity(0.08)
    }
}
