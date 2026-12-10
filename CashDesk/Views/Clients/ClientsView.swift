import SwiftData
import SwiftUI

struct ClientsView: View {
    @Environment(AppState.self) private var appState
    @Query(sort: \Client.company) private var queriedClients: [Client]
    private var clients: [Client] { queriedClients.alive }
    @State private var filter: ClientFilter = .active
    @State private var sortOrder = [KeyPathComparator(\Client.updatedAt, order: .reverse)]

    var body: some View {
        let visible = ClientQuery.apply(clients, filter: filter, search: appState.clientSearchText)
            .sorted(using: sortOrder)

        VStack(spacing: 0) {
            ClientFilterBar(clients: clients, filter: $filter)
            Divider()
            if clients.isEmpty {
                EmptyStateView(
                    title: "Nie masz jeszcze klientów",
                    symbol: "person.2",
                    message: "Dodaj firmę, do której chcesz się odezwać – CashDesk przypomni Ci o kolejnych krokach.",
                    actionTitle: "Dodaj pierwszego klienta"
                ) {
                    appState.showQuickAdd()
                }
            } else if visible.isEmpty {
                if appState.clientSearchText.trimmed.isEmpty {
                    EmptyStateView(
                        title: "Pusto w tym filtrze",
                        symbol: "line.3.horizontal.decrease.circle",
                        message: "Żaden klient nie pasuje do filtra „\(filter.title)”.",
                        actionTitle: "Pokaż wszystkich"
                    ) {
                        filter = .all
                    }
                } else {
                    ContentUnavailableView.search(text: appState.clientSearchText)
                }
            } else {
                ClientsTable(clients: visible, sortOrder: $sortOrder)
            }
        }
        .navigationTitle("Klienci")
        .navigationSubtitle(PolishPlural.clients(visible.count))
        .searchable(text: appState.binding(\.clientSearchText), placement: .toolbar, prompt: "Firma, osoba, miasto, telefon…")
        .modifier(SearchFocusModifier(request: appState.searchFocusRequest))
    }
}

/// ⌘F focuses the search field (API available from macOS 15; on 14 ⌘F only switches to this view).
private struct SearchFocusModifier: ViewModifier {
    let request: Int

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            FocusingContent(content: content, request: request)
        } else {
            content
        }
    }

    @available(macOS 15.0, *)
    private struct FocusingContent: View {
        let content: SearchFocusModifier.Content
        let request: Int
        @FocusState private var isFocused: Bool

        var body: some View {
            content
                .searchFocused($isFocused)
                .onChange(of: request, initial: true) { _, newValue in
                    if newValue > 0 { isFocused = true }
                }
        }
    }
}

#Preview {
    ClientsView()
        .environment(AppState())
        .modelContainer(PreviewData.container)
        .frame(width: 1000, height: 600)
}
