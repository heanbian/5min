import SwiftUI

@main
struct FiveMinWatchApp: App {
    @StateObject private var model = WatchTimerModel()

    var body: some Scene {
        WindowGroup {
            WatchTimerView()
                .environmentObject(model)
                .onAppear { model.activate() }
        }
    }
}
