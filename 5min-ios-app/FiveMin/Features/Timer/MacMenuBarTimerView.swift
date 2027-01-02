import SwiftUI

#if targetEnvironment(macCatalyst)
/// Compact countdown for the Mac menu bar.
struct MacMenuBarTimerView: View {
    @Environment(TimerViewModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: FiveMinDimens.spaceSm) {
            Text(model.brandTitle)
                .font(FiveMinFont.ui(FiveMinDimens.fsUi, weight: .semibold))
                .foregroundStyle(FiveMinColor.brandStrong)
                .lineLimit(1)
            Text(model.menuBarTimeText)
                .font(.largeTitle.weight(.semibold).monospacedDigit())
                .foregroundStyle(FiveMinColor.ink)
            Text(model.statusText)
                .font(FiveMinFont.ui(FiveMinDimens.fsCaption, weight: .medium))
                .foregroundStyle(FiveMinColor.muted)
            HStack(spacing: FiveMinDimens.controlGap) {
                Button {
                    model.toggleStart()
                } label: {
                    Text(model.startLabel)
                        .frame(maxWidth: .infinity)
                }
                .keyboardShortcut(.defaultAction)
                .fiveMinProminentButton()
                Button {
                    model.reset()
                } label: {
                    Text(model.t("reset"))
                        .frame(maxWidth: .infinity)
                }
                .fiveMinBorderedButton()
                .disabled(!model.canReset)
            }
        }
        .padding(FiveMinDimens.spaceMd)
        .frame(width: 240)
        .background(FiveMinColor.bg)
    }
}

/// Mac Catalyst hides `MenuBarExtra` / `NSStatusItem` at compile time.
/// AppKit is still present at runtime, so the status item is created through the Objective-C runtime.
@MainActor
final class MacMenuBarController: NSObject {
    static let shared = MacMenuBarController()

    private var statusItem: NSObject?
    private var model: TimerViewModel?
    private var tick: Timer?

    func attach(_ model: TimerViewModel) {
        self.model = model
        if statusItem == nil {
            statusItem = makeStatusItem()
            if let button = statusItem?.value(forKey: "button") as? NSObject {
                button.setValue(self, forKey: "target")
                button.setValue(NSSelectorFromString("statusItemClicked"), forKey: "action")
            }
        }
        refreshTitle()
        tick?.invalidate()
        tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshTitle()
            }
        }
    }

    @objc private func statusItemClicked() {
        model?.toggleStart()
    }

    private func refreshTitle() {
        guard let button = statusItem?.value(forKey: "button") as? NSObject else { return }
        button.setValue(model?.menuBarLabel ?? "Toilet Timer", forKey: "title")
    }

    private func makeStatusItem() -> NSObject? {
        guard let raw = FiveMinMakeStatusItem() else { return nil }
        return Unmanaged<NSObject>.fromOpaque(raw).takeUnretainedValue()
    }
}

@_silgen_name("FiveMinMakeStatusItem")
private func FiveMinMakeStatusItem() -> UnsafeMutableRawPointer?
#endif
