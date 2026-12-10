import SwiftUI

/// The last 5 history entries across all clients.
struct RecentActivityCard: View {
    let activities: [Activity]
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            SectionHeader(title: "Ostatnia aktywność", symbol: "clock", tint: Theme.brandText)
            if activities.isEmpty {
                Text("Tu pojawią się Twoje ostatnie kontakty.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(activities) { activity in
                Button {
                    if let id = activity.client?.id { appState.openClient(id) }
                } label: {
                    HStack(alignment: .top, spacing: Theme.Spacing.s) {
                        Image(systemName: activity.type.symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(activity.isSystem ? Color.secondary : Theme.brandText)
                            .frame(width: 24, height: 24)
                            .background(activity.isSystem ? Theme.subtleFill : Theme.brandSoft, in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(activity.client?.company ?? "Klient")
                                .font(.callout.weight(.medium))
                                .lineLimit(1)
                            Text(activity.text)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 4)
                        Text(Formatters.relativeDay(activity.date))
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Formatters.relativeDateTime(activity.date))
            }
        }
        .card()
    }
}
