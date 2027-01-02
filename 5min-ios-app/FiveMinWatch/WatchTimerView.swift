import SwiftUI

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchTimerModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Spacer(minLength: 0)

                Text(format(model.remainMs))
                    .font(.largeTitle.monospacedDigit().weight(.semibold))
                    .foregroundStyle(timeColor)
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .accessibilityLabel(format(model.remainMs))

                Text(model.statusText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(timeColor == .primary ? Color.secondary : timeColor)
                    .lineLimit(1)

                Button(model.startLabel) {
                    model.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .font(.headline)
                .handGestureShortcut(.primaryAction)
                .disabled(!model.privacyAccepted && !model.running && !model.paused)

                if !model.running && !model.paused {
                    sceneChips
                }

                if model.canReset {
                    Button(model.resetLabel) {
                        model.reset()
                    }
                    .buttonStyle(.bordered)
                    .font(.body.weight(.semibold))
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(model.sceneLabel(model.selectedSceneId))
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var timeColor: Color {
        if model.remainMs <= 0 && !model.running && !model.paused { return .red }
        if model.running && model.remainMs <= 60_000 { return .orange }
        if model.running { return .green }
        return .primary
    }

    private var sceneChips: some View {
        HStack(spacing: 4) {
            ForEach(WatchTimerModel.commonScenes, id: \.self) { sceneId in
                Button(model.sceneLabel(sceneId)) {
                    model.selectScene(sceneId)
                }
                .font(.caption2.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(model.selectedSceneId == sceneId ? Color.green : .secondary)
                .disabled(!model.privacyAccepted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minHeight: 32)
            }
        }
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
