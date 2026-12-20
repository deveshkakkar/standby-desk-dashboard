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
        guard ProcessInfo.processInfo.arguments.contains("-UITestSession") else { return nil }
        switch ProcessInfo.processInfo.environment["UITestAppearance"] {
        case "Dark": return .dark
        case "Light": return .light
        default: return nil
        }
    }

    private var isolatedUITestLibrary: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-UITestSession") && arguments.contains("-UITestInMemoryLibrary")
        #else
        return false
        #endif
    }

    var body: some Scene {
        WindowGroup {
            AppRootView(testAppearance: testAppearance)
                #if DEBUG && targetEnvironment(simulator)
                .task { AcceptanceTouches.install() }
                #endif
        }
        .modelContainer(for: Dashboard.self, inMemory: isolatedUITestLibrary)
    }
}

#if DEBUG && targetEnvironment(simulator)
// A passive touch trace for uncut, opt-in simulator acceptance recordings.
private final class AcceptanceTouches: UIGestureRecognizer {
    private let dot = CALayer()

    static func install() {
        guard ProcessInfo.processInfo.arguments.contains("-ShowAcceptanceTouches"),
              let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow,
              window.gestureRecognizers?.contains(where: { $0 is AcceptanceTouches }) != true else { return }
        let trace = AcceptanceTouches(target: nil, action: nil)
        trace.cancelsTouchesInView = false
        trace.delaysTouchesEnded = false
        trace.dot.bounds = CGRect(x: 0, y: 0, width: 32, height: 32)
        trace.dot.cornerRadius = 16
        trace.dot.borderWidth = 2
        trace.dot.borderColor = UIColor.white.cgColor
        trace.dot.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.6).cgColor
        trace.dot.zPosition = 10000
        trace.dot.opacity = 0
        window.layer.addSublayer(trace.dot)
        window.addGestureRecognizer(trace)
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    private func mark(_ touches: Set<UITouch>) {
        guard let touch = touches.first else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dot.removeAllAnimations()
        dot.position = touch.location(in: view)
        dot.opacity = 1
        CATransaction.commit()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { mark(touches) }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { mark(touches) }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { state = .failed }
    override func reset() {
        super.reset()
        dot.opacity = 0
    }
}
#endif
