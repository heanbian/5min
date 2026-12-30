import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Platform gates for the shared timer. Live Activities, widgets, and the idle timer stay on the systems that provide them.
enum PlatformCapabilities {
    static var supportsLiveActivities: Bool {
        #if os(iOS) && !targetEnvironment(macCatalyst)
        true
        #else
        false
        #endif
    }

    static func setIdleTimerDisabled(_ disabled: Bool) {
        #if os(iOS) || os(visionOS)
        UIApplication.shared.isIdleTimerDisabled = disabled
        #endif
    }

    static func reloadHomeWidget() {
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadTimelines(ofKind: "TimerHomeWidget")
        #endif
    }

    static func reloadAllWidgets() {
        #if canImport(WidgetKit) && os(iOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
