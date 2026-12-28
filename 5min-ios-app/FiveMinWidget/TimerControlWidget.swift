import AppIntents
import SwiftUI
import WidgetKit

struct TimerControlValue {
    var running: Bool
    var paused: Bool

    var symbol: String {
        if running { return "pause.fill" }
        if paused { return "play.fill" }
        return "timer"
    }

    var label: String {
        if running { return WidgetCopy.pause }
        if paused { return WidgetCopy.resume }
        return WidgetCopy.startToilet
    }
}

struct TimerControlProvider: ControlValueProvider {
    var previewValue: TimerControlValue {
        TimerControlValue(running: false, paused: false)
    }

    func currentValue() async throws -> TimerControlValue {
        let snap = TimerSurfaceController.currentSnapshot()
        return TimerControlValue(
            running: snap.running && snap.remainMs > 0,
            paused: snap.active && !snap.running && snap.remainMs > 0
        )
    }
}

struct TimerControlWidget: ControlWidget {
    static let kind = "TimerControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: TimerControlProvider()) { value in
            ControlWidgetButton(action: ToggleTimerIntent()) {
                Label(value.label, systemImage: value.symbol)
            }
        }
        .displayName(LocalizedStringResource("control.timer.displayName"))
        .description(LocalizedStringResource("control.timer.description"))
    }
}
