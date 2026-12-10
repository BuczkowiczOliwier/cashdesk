import SwiftUI

/// Initials on a colour derived from the company name (stable between launches).
struct AvatarView: View {
    let name: String
    var size: CGFloat = 28

    var body: some View {
        let color = Self.color(for: name)
        Text(Self.initials(for: name))
            .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .strokeBorder(color.opacity(0.22), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }

    /// First letters of the first two meaningful words, skipping quotes and legal forms.
    static func initials(for name: String) -> String {
        let ignored: Set<String> = ["sp.", "z", "o.o.", "s.c.", "sa", "i", "&"]
        let words = name
            .components(separatedBy: CharacterSet.alphanumerics.inverted.subtracting(CharacterSet(charactersIn: ".")))
            .filter { !$0.isEmpty && !ignored.contains($0.lowercased()) }
        let letters = words.prefix(2).compactMap(\.first).map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }

    /// Text-safe palette (AA on its own tint in both modes): stage colours + ink blue.
    private static let palette: [Color] = PipelineStage.allCases.filter { $0 != .lost }.map(\.color) + [Theme.chart[1]]

    /// Deterministic hash (String.hashValue is randomised per launch).
    static func color(for name: String) -> Color {
        let hash = name.unicodeScalars.reduce(UInt32(5381)) { ($0 << 5) &+ $0 &+ $1.value }
        return palette[Int(hash % UInt32(palette.count))]
    }
}

#Preview {
    HStack {
        AvatarView(name: "Piekarnia „Pod Kłosem”", size: 44)
        AvatarView(name: "Auto-Serwis Kowalczyk", size: 32)
        AvatarView(name: "", size: 28)
    }
    .padding()
}
