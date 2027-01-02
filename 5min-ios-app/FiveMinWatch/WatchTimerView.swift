import SwiftUI

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchTimerModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(model.brandSafe)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(format(model.remainMs))
                    .font(.largeTitle.monospacedDigit().weight(.semibold))
                    .foregroundStyle(model.running ? Color.green : .primary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.vertical, 2)
                Button(model.startLabel) {
                    model.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .font(.headline)
                .handGestureShortcut(.primaryAction)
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
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
    }

    private var sceneChips: some View {
        HStack(spacing: 4) {
            ForEach(WatchTimerModel.commonScenes, id: \.self) { sceneId in
                Button(model.sceneLabel(sceneId)) {
                    model.selectScene(sceneId)
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .tint(model.selectedSceneId == sceneId ? Color.green : .secondary)
                .disabled(!model.privacyAccepted)
            }
        }
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
