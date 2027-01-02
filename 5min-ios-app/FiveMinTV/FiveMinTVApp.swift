import SwiftUI

@main
struct FiveMinTVApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = TimerViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            TVRootView()
                .environment(model)
                .tint(FiveMinColor.brand)
                .task {
                    model.bootstrap()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                model.reconcileTimerAfterForeground()
            case .background:
                model.persistForBackground()
            default:
                break
            }
        }
    }
}
