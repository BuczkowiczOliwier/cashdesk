import SwiftData
import SwiftUI

/// Shows the client's engagement (prospect, in progress, maintenance) and the actions that move them.
struct EngagementSection: View {
    let client: Client
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        let engagement = client.engagement
        InspectorSection(title: "Współpraca", symbol: engagement.symbol, highlight: engagement == .prospect ? nil : engagement.color) {
            if engagement != .prospect {
                EngagementBadge(engagement: engagement, compact: true)
            }
        } content: {
            switch engagement {
            case .prospect:
                if client.stage == .offer || client.stage == .negotiation {
                    Button {
                        move(to: .realization)
                    } label: {
                        Label("Wygrany → Rozpocznij realizację", systemImage: "trophy.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.brand)
                    .help("Klient się zgodził: etap „W realizacji”, plan płatności 50/50 i przeniesienie do Realizacji")
                } else {
                    Text("Potencjalny klient – jest w lejku i w kolejce dzwonienia.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            case .realization:
                ProjectPhaseBar(client: client) { move(to: .care) }
                HStack(spacing: Theme.Spacing.xs) {
                    DeadlineBadge(date: client.projectDeadline)
                    Spacer(minLength: 0)
                    PaymentStatusMenu(client: client)
                }
            case .care:
                HStack(spacing: Theme.Spacing.xs) {
                    Text(client.careMonthlyFee > 0 ? "\(Formatters.currency(client.careMonthlyFee)) / mies." : "Bez abonamentu")
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                    if let start = client.careStartDate {
                        Text("od \(Formatters.mediumDate(start))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Button("Opieka") { appState.select(.care) }
                        .buttonStyle(.chip)
                        .help("Przejdź do zakładki Opieka")
                }
            }

            FlowLayout(spacing: 6, lineSpacing: 6) {
                if engagement != .realization {
                    Button("Przenieś do Realizacji", systemImage: ClientEngagement.realization.symbol) { move(to: .realization) }
                        .buttonStyle(.chip)
                }
                if engagement != .care {
                    Button("Przenieś do Opieki…", systemImage: ClientEngagement.care.symbol) { move(to: .care) }
                        .buttonStyle(.chip)
                }
                if engagement != .prospect {
                    Button("Cofnij do potencjalnych", systemImage: "arrow.uturn.backward") { move(to: .prospect) }
                        .buttonStyle(.chip)
                }
            }
        }
    }

    private func move(to engagement: ClientEngagement) {
        withAnimation(Theme.snappy) {
            appState.requestMove(client, to: engagement, context: context)
        }
    }
}
