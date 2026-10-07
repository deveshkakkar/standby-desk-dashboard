import Foundation
import WidgetKit

protocol ClockWidgetSnapshotPublishing {
    func publish(dashboard: Dashboard) throws
    func remove(dashboard: Dashboard) throws
}

protocol ClockWidgetTimelineReloading {
    func reloadClockWidget()
}

enum ClockWidgetSnapshotPublishingError: Error {
    case missingDashboardIdentifier
}

struct WidgetCenterClockWidgetTimelineReloader: ClockWidgetTimelineReloading {
    func reloadClockWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.clock)
    }
}

struct AppClockWidgetSnapshotPublisher: ClockWidgetSnapshotPublishing {
    private let writer: any ClockWidgetSnapshotWriting
    private let deleter: any ClockWidgetSnapshotDeleting
    private let reloader: any ClockWidgetTimelineReloading
    private let now: () -> Date
    private let timeZone: () -> TimeZone

    init(
        writer: any ClockWidgetSnapshotWriting = ClockWidgetSnapshotStore.appGroup(),
        deleter: (any ClockWidgetSnapshotDeleting)? = nil,
        reloader: any ClockWidgetTimelineReloading = WidgetCenterClockWidgetTimelineReloader(),
        now: @escaping () -> Date = { .now },
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent }
    ) {
        self.writer = writer
        self.deleter = deleter ?? ClockWidgetSnapshotStore.appGroup()
        self.reloader = reloader
        self.now = now
        self.timeZone = timeZone
    }

    func publish(dashboard: Dashboard) throws {
        guard let dashboardID = dashboard.id else {
            throw ClockWidgetSnapshotPublishingError.missingDashboardIdentifier
        }

        let snapshot = ClockWidgetSnapshot(
            dashboardID: dashboardID,
            dashboardName: dashboard.name,
            timeZoneIdentifier: dashboard.timeZoneIdentifier ?? timeZone().identifier,
            publishedAt: now()
        )

        try writer.publish(snapshot)
        reloader.reloadClockWidget()
    }

    func remove(dashboard: Dashboard) throws {
        guard let dashboardID = dashboard.id else {
            throw ClockWidgetSnapshotPublishingError.missingDashboardIdentifier
        }

        try deleter.delete(dashboardID: dashboardID)
        reloader.reloadClockWidget()
    }
}
