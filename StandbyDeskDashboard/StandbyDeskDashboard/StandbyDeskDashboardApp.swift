import SwiftData
import SwiftUI
import UIKit

@main
struct StandbyDeskDashboardApp: App {
    init() {
        UITabBar.appearance().unselectedItemTintColor = .label
        StandbyDeskAppShortcuts.updateAppShortcutParameters()
    }

    private var testAppearance: ColorScheme? {
        guard ProcessInfo.processInfo.arguments.contains("-UITestSkipWelcome") else { return nil }
        switch ProcessInfo.processInfo.environment["UITestAppearance"] {
        case "Dark": return .dark
        case "Light": return .light
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .tint(.indigo)
                .preferredColorScheme(testAppearance)
        }
        .modelContainer(for: Dashboard.self)
    }
}
