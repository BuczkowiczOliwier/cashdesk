import SwiftData
import SwiftUI

/// Empty dashboard: logo, a short pitch and two ways to start.
struct WelcomeView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            BrandLogo(variant: .vertical, height: 120)
            VStack(spacing: Theme.Spacing.xs) {
                Text("Witaj w CashDesk")
                    .font(.largeTitle.weight(.bold))
                Text("Twój osobisty CRM: follow-upy, lejek sprzedaży, płatności i statystyki w jednym miejscu.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
            }
            HStack(spacing: Theme.Spacing.s) {
                Button {
                    appState.showQuickAdd()
                } label: {
                    Label("Dodaj pierwszego klienta", systemImage: "plus")
                }
                .buttonStyle(.brand)
                .controlSize(.large)

                Button {
                    withAnimation(Theme.snappy) {
                        _ = SampleDataService(context: context).load()
                    }
                } label: {
                    Label("Wczytaj przykładowe dane", systemImage: "wand.and.stars")
                }
                .buttonStyle(.brandSoft)
                .help("Ok. 20 fikcyjnych firm z Podkarpacia – usuniesz je w Ustawieniach")
            }
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.windowBackground)
    }
}

#Preview {
    WelcomeView()
        .environment(AppState())
        .modelContainer(ModelContainerFactory.makeInMemoryContainer())
}
