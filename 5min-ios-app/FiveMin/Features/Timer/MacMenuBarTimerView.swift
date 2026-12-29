import SwiftUI

#if targetEnvironment(macCatalyst)
/// Compact countdown for the Mac menu bar.
struct MacMenuBarTimerView: View {
    @Environment(TimerViewModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text(model.t("liveViewBrandSafe"))
                .font(.headline)
            Text(model.menuBarTimeText)
                .font(.system(size: 34, weight: .semibold, design: .rounded).monospacedDigit())
            HStack(spacing: 8) {
                Button(model.startLabel) { model.toggleStart() }
                    .keyboardShortcut(.defaultAction)
                Button(model.t("reset")) { model.reset() }
                    .disabled(!model.canReset)
            }
        }
        .padding(21)
        .frame(width: 220)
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
