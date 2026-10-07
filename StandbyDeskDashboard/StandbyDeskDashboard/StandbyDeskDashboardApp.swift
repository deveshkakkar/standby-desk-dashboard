import SwiftData
import SwiftUI

@main
struct StandbyDeskDashboardApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: Dashboard.self)
    }
}

