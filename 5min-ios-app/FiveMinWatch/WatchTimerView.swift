import SwiftUI

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchTimerModel

    private let brand = Color(red: 0.184, green: 0.604, blue: 0.408)
    private let brandStrong = Color(red: 0.545, green: 0.812, blue: 0.604)

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(model.brandSafe)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(brandStrong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(format(model.remainMs))
                    .font(.system(size: 36, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(model.running ? brandStrong : .primary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .padding(.vertical, 2)
                Button(model.startLabel) {
                    model.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(brand)
                .font(.system(size: 16, weight: .semibold))
                .frame(minHeight: 36)
                .handGestureShortcut(.primaryAction)
                if !model.running && !model.paused {
                    sceneChips
                }
                if model.canReset {
                    Button(model.resetLabel) {
                        model.reset()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .frame(minHeight: 32)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
        }
    }

    private var sceneChips: some View {
        HStack(spacing: 4) {
            ForEach(WatchTimerModel.commonScenes, id: \.self) { sceneId in
                Button(model.sceneLabel(sceneId)) {
                    model.selectScene(sceneId)
                }
                .font(.system(size: 12, weight: .semibold))
                .buttonStyle(.bordered)
                .tint(model.selectedSceneId == sceneId ? brand : .secondary)
                .disabled(!model.privacyAccepted)
            }
        }
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
