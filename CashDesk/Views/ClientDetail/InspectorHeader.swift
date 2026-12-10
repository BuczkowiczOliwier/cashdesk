import SwiftUI

struct InspectorHeader: View {
    @Bindable var client: Client

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            AvatarView(name: client.company, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                TextField("Nazwa firmy", text: $client.company, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.title2.weight(.bold))
                    .lineLimit(1...3)
                    .onSubmit { client.touchIfStale() }
                    .help("Kliknij, aby zmienić nazwę firmy")
                    .accessibilityLabel("Nazwa firmy")
                let details = [client.industry, client.city].filter { !$0.trimmed.isEmpty }
                if !details.isEmpty {
                    Text(details.joined(separator: " · "))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if client.engagement != .prospect {
                    EngagementBadge(engagement: client.engagement)
                        .padding(.top, 2)
                }
                HStack(spacing: Theme.Spacing.xs) {
                    Text(client.value > 0 ? Formatters.currency(client.value) : "Bez wyceny")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(client.value > 0 ? Theme.brandText : .secondary)
                        .contentTransition(.numericText())
                    if let package = client.packageName {
                        Text(package)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Theme.subtleFill, in: Capsule())
                    }
                }
                .padding(.top, 2)
            }
        }
    }
}
