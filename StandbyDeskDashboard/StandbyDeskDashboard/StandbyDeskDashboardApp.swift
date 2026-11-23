import SwiftData
import SwiftUI

@main
struct StandbyDeskDashboardApp: App {
    init() {
        StandbyDeskAppShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
        .modelContainer(for: Dashboard.self)
    }
}
