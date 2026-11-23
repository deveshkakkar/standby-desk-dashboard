import EventKit
import Foundation
import UIKit
import WidgetKit

enum WidgetCatalogDiagnosticsState: Equatable, Sendable {
    case healthy
    case fallback(String)
    case unpublished(String)

    var title: String {
        switch self { case .healthy: "Widget data is ready"; case .fallback: "Widget data needs attention"; case .unpublished: "Widget data is not published" }
    }
    var message: String {
        switch self { case .healthy: "The App Group is available and the latest clock snapshot is published."; case .fallback(let text), .unpublished(let text): text }
    }
}

enum CalendarAccessState: Equatable, Sendable {
    case authorized, notDetermined, denied, restricted, unavailable
    init(status: EKAuthorizationStatus) {
        switch status { case .fullAccess, .authorized: self = .authorized; case .notDetermined: self = .notDetermined; case .denied: self = .denied; case .restricted: self = .restricted; case .writeOnly: self = .unavailable; @unknown default: self = .unavailable }
    }
}

func settingsOpenFailureMessage(opened: Bool) -> String? {
    opened ? nil : "Settings could not be opened. Open Settings manually to restore Calendar access."
}

protocol WidgetTimelineReloading { func reloadTimelines(ofKind kind: String) }
struct WidgetCenterTimelineReloader: WidgetTimelineReloading { func reloadTimelines(ofKind kind: String) { WidgetCenter.shared.reloadTimelines(ofKind: kind) } }

struct WidgetCatalogReloadCoordinator {
    private let reloader: any WidgetTimelineReloading
    init(reloader: any WidgetTimelineReloading = WidgetCenterTimelineReloader()) { self.reloader = reloader }
    func reloadAll() -> [String] {
        let kinds = DeskWidgetKind.allCases.map(\.widgetKindIdentifier)
        kinds.forEach { reloader.reloadTimelines(ofKind: $0) }
        return kinds
    }
}

struct WidgetCatalogDiagnostics {
    let snapshotStore: any ClockWidgetSnapshotReading
    init(snapshotStore: any ClockWidgetSnapshotReading = ClockWidgetSnapshotStore.appGroup()) { self.snapshotStore = snapshotStore }
    func state() -> WidgetCatalogDiagnosticsState {
        guard snapshotStore.appGroupAvailable else { return .fallback("The shared App Group is unavailable in this build, so widget data may remain on its fallback state.") }
        switch snapshotStore.diagnosticLoad() {
        case .snapshot: return .healthy
        case .missing: return .unpublished("No clock snapshot has been published yet. Open a dashboard to publish widget data.")
        case .corrupt: return .fallback("The last clock snapshot could not be read. Reloading is safe and best-effort.")
        case .unsupportedVersion(let version): return .fallback("The clock snapshot uses unsupported version \(version). Update the app or reload widgets.")
        }
    }
}

protocol AppSettingsOpening { @MainActor func openSettings() -> Bool }
struct UIApplicationSettingsOpener: AppSettingsOpening {
    @MainActor func openSettings() -> Bool {
        guard let url = URL(string: UIApplication.openSettingsURLString), UIApplication.shared.canOpenURL(url) else { return false }
        UIApplication.shared.open(url)
        return true
    }
}
