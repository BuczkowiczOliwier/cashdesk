import SwiftUI

extension ClientEngagement {
    var color: Color {
        switch self {
        case .prospect: Theme.slate
        case .realization: PipelineStage.inProgress.color
        case .care: PipelineStage.done.color
        }
    }
}

/// „REALIZACJA” / „OPIEKA” capsule shown next to the client everywhere. Nothing for prospects.
struct EngagementBadge: View {
    let engagement: ClientEngagement
    var compact = false

    var body: some View {
        if engagement != .prospect {
            HStack(spacing: 3) {
                Image(systemName: engagement.symbol)
                    .imageScale(.small)
                Text(engagement.badgeTitle)
                    .lineLimit(1)
            }
            .font(compact ? .caption2.weight(.bold) : .caption.weight(.bold))
            .kerning(0.4)
            .foregroundStyle(engagement.color)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 2 : 3)
            .background(engagement.color.opacity(0.13), in: Capsule())
            .overlay { Capsule().strokeBorder(engagement.color.opacity(0.35), lineWidth: 0.5) }
            .fixedSize()
            .help(engagement == .realization ? "Strona w trakcie realizacji" : "Strona w stałej opiece")
            .accessibilityLabel(engagement.title)
        }
    }
}

#Preview {
    VStack(alignment: .leading) {
        EngagementBadge(engagement: .realization)
        EngagementBadge(engagement: .care, compact: true)
    }
    .padding()
}
