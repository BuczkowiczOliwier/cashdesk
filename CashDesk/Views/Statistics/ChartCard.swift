import SwiftUI

/// Card with a title, an optional accessory and a chart (or an empty hint).
struct ChartCard<Content: View, Accessory: View>: View {
    let title: String
    let symbol: String
    var subtitle: String?
    var isEmpty = false
    var emptyText = "Za mało danych, żeby coś pokazać."
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Label(title, systemImage: symbol)
                        .font(.headline)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                accessory
            }
            if isEmpty {
                Text(emptyText)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140)
            } else {
                content
            }
        }
        .card()
    }
}

extension ChartCard where Accessory == EmptyView {
    init(title: String, symbol: String, subtitle: String? = nil, isEmpty: Bool = false,
         emptyText: String = "Za mało danych, żeby coś pokazać.", @ViewBuilder content: () -> Content) {
        self.init(title: title, symbol: symbol, subtitle: subtitle, isEmpty: isEmpty, emptyText: emptyText,
                  accessory: { EmptyView() }, content: content)
    }
}
