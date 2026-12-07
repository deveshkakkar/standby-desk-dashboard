import SwiftData
import SwiftUI
import UIKit

@main
struct StandbyDeskDashboardApp: App {
    init() {
        // SwiftUI can replace unselectedItemTintColor from its item appearance.
        // Set each layout so small tab labels retain label contrast on iOS 18/26.
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        for itemAppearance in [tabAppearance.stackedLayoutAppearance,
                               tabAppearance.inlineLayoutAppearance,
                               tabAppearance.compactInlineLayoutAppearance] {
            itemAppearance.normal.iconColor = .label
            itemAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.label]
        }
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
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

    private var isolatedUITestLibrary: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-UITestSkipWelcome") && arguments.contains("-UITestInMemoryLibrary")
        #else
        return false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .tint(.indigo)
                .preferredColorScheme(testAppearance)
        }
        .modelContainer(for: Dashboard.self, inMemory: isolatedUITestLibrary)
    }
}
