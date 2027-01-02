import SwiftUI

@main
struct FiveMinApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = TimerViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(model)
                .tint(FiveMinColor.brand)
                .task {
                    model.bootstrap()
                    #if targetEnvironment(macCatalyst)
                    MacMenuBarController.shared.attach(model)
                    #endif
                }
                .onOpenURL { url in
                    // UIScene / SwiftUI path (replaces deprecated UIApplicationDelegate open-URL APIs).
                    model.handleDeepLink(url)
                }
        }
        // Resizable windows for Mac Catalyst / Designed for iPad on Mac / Duo / Vision Pro.
        #if os(visionOS)
        // φ window: 960 × 593 keeps the two-column timer readable without crowding the room.
        .defaultSize(width: 1040, height: 642)
        #else
        .defaultSize(width: 420, height: 780)
        #endif
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.reconcileTimerAfterForeground()
                model.consumeShortcutPending()
                model.scheduleCloudSyncIfNeeded()
            case .background:
                // Only `.background` — `.inactive` (Control Center) would double-flush.
                model.persistForBackground()
            default:
                break
            }
        }
    }
}
