import SwiftUI

/// Chips: Aktywni / Wszyscy / every stage, each with a live count.
struct ClientFilterBar: View {
    let clients: [Client]
    @Binding var filter: ClientFilter

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Theme.Spacing.xs) {
                ForEach(ClientFilter.allFilters) { item in
                    FilterChip(
                        title: item.title,
                        count: ClientQuery.count(clients, filter: item),
                        color: color(for: item),
                        isSelected: filter == item
                    ) {
                        withAnimation(Theme.snappy) { filter = item }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, Theme.Spacing.xs)
        }
    }

    private func color(for filter: ClientFilter) -> Color? {
        if case .stage(let stage) = filter { return stage.color }
        return nil
    }
}

private struct FilterChip: View {
    let title: String
    let count: Int
    let color: Color?
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let color {
                    Circle().fill(color).frame(width: 7, height: 7)
                }
                Text(title)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? Theme.brandText : .secondary)
            }
            .font(.callout.weight(isSelected ? .semibold : .regular))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(background, in: Capsule())
            .overlay {
                Capsule().strokeBorder(isSelected ? Theme.brand.opacity(0.5) : Theme.cardBorder, lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityLabel("\(title), \(count)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var background: Color {
        if isSelected { return Theme.brandSoft }
        return isHovering ? Theme.subtleFill : .clear
    }
}
