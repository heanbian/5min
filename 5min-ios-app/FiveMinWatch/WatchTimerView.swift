import SwiftUI

struct WatchTimerView: View {
    @EnvironmentObject private var model: WatchTimerModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: 8)

                VStack(spacing: 8) {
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
                }

                Button(model.startLabel) {
                    model.toggle()
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .font(.headline)
                .handGestureShortcut(.primaryAction)
                .disabled(!model.privacyAccepted && !model.running && !model.paused)
                .padding(.top, 18)

                if !model.running && !model.paused {
                    sceneChips
                        .padding(.top, 16)
                }

                if model.canReset {
                    Button(model.resetLabel) {
                        model.reset()
                    }
                    .buttonStyle(.bordered)
                    .font(.body.weight(.semibold))
                    .padding(.top, 12)
                }

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("")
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
        ViewThatFits(in: .horizontal) {
            watchChipRow
            ScrollView(.horizontal, showsIndicators: false) {
                watchChipRow
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var watchChipRow: some View {
        HStack(spacing: 10) {
            ForEach(WatchTimerModel.commonScenes, id: \.self) { sceneId in
                let selected = model.selectedSceneId == sceneId
                Button {
                    model.selectScene(sceneId)
                } label: {
                    Text(model.sceneLabel(sceneId))
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 28)
                        .foregroundStyle(selected ? Color.green : Color.primary)
                        .background(selected ? Color.green.opacity(0.22) : Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                .disabled(!model.privacyAccepted)
            }
        }
    }

    private func format(_ ms: Int64) -> String {
        let total = max(0, ms / 1000)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
