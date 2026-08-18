	import	 SwiftUI
import UserNotifications

@main
struct RestCountdownApp: App {
    @StateObject private var store = RestTimerStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let center = UNUserNotificationCenter.current()
        // Remove requests created by older builds that used empty notifications
        // for background countdown sounds.
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
                .onChange(of: scenePhase) { _, phase in
                    store.setAppActive(phase == .active)
                }
        }
    }
}
