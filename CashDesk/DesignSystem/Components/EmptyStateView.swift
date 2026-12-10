import SwiftUI

/// `ContentUnavailableView` with an optional call to action.
struct EmptyStateView: View {
    let title: String
    let symbol: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(message)
        } actions: {
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.brand)
            }
        }
    }
}

#Preview {
    EmptyStateView(title: "Brak klientów", symbol: "person.2", message: "Dodaj pierwszego klienta, żeby zacząć.",
                   actionTitle: "Dodaj pierwszego klienta") {}
}
