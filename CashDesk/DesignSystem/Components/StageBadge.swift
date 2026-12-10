import SwiftUI

/// Coloured capsule with the stage name.
struct StageBadge: View {
    let stage: PipelineStage
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(stage.color)
                .frame(width: 6, height: 6)
            Text(stage.title)
                .lineLimit(1)
        }
        .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
        .foregroundStyle(stage.color)
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 2 : 3)
        .background(stage.color.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Etap: \(stage.title)")
    }
}

/// Generic tinted capsule („Wpłacono 50%”, „Po terminie”).
struct TintedBadge: View {
    let text: String
    var symbol: String?
    var tint: Color

    var body: some View {
        HStack(spacing: 3) {
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(tint.opacity(0.12), in: Capsule())
    }
}

#Preview {
    VStack(alignment: .leading) {
        ForEach(PipelineStage.allCases) { StageBadge(stage: $0) }
        TintedBadge(text: "Po terminie", symbol: "exclamationmark.circle.fill", tint: Theme.overdue)
    }
    .padding()
}
