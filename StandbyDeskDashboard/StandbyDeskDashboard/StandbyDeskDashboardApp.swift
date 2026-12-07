import SwiftData
import SwiftUI
import UIKit

@main
struct StandbyDeskDashboardApp: App {
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestDisableAnimations") {
            UIView.setAnimationsEnabled(false)
        }
        #endif
        // Explicit item appearances also cover the opaque tab bar on older iOS.
        let unselectedColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0.75, alpha: 1)
                : UIColor(white: 0.35, alpha: 1)
        }
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        for layout in [appearance.stackedLayoutAppearance,
                       appearance.inlineLayoutAppearance,
                       appearance.compactInlineLayoutAppearance] {
            layout.normal.iconColor = unselectedColor
            layout.normal.titleTextAttributes = [.foregroundColor: unselectedColor]
        }
        let tabBar = UITabBar.appearance()
        tabBar.unselectedItemTintColor = unselectedColor
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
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
