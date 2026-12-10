import SwiftUI

/// Circular progress of the daily contact goal.
struct GoalRing: View {
    let progress: Double
    var lineWidth: CGFloat = 5
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.brand.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(Theme.brand, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if progress >= 1 {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.32, weight: .bold))
                    .foregroundStyle(Theme.brandText)
            }
        }
        .frame(width: size, height: size)
        .animation(.snappy, value: progress)
    }
}

#Preview {
    HStack { GoalRing(progress: 0.6); GoalRing(progress: 1) }.padding()
}
