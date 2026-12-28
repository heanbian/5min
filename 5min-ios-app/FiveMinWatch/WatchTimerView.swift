import SwiftUI

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchTimerModel

    var body: some View {
        VStack(spacing: 8) {
            Text(model.brandSafe)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(format(model.remainMs))
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Button(model.startLabel) {
                model.toggle()
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.18, green: 0.60, blue: 0.41))
        }
        .padding(.horizontal, 4)
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
