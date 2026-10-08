import SwiftData
import SwiftUI

@main
struct StandbyDeskDashboardApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
        .modelContainer(for: Dashboard.self)
    }
}
