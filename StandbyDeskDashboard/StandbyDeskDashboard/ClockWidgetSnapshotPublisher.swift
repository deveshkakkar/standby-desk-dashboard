import Foundation
import WidgetKit

protocol ClockWidgetSnapshotPublishing {
    func publish(dashboard: Dashboard) throws
}

protocol ClockWidgetTimelineReloading {
    func reloadClockWidget()
}

struct WidgetCenterClockWidgetTimelineReloader: ClockWidgetTimelineReloading {
    func reloadClockWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.clock)
    }
}

struct AppClockWidgetSnapshotPublisher: ClockWidgetSnapshotPublishing {
    private let writer: any ClockWidgetSnapshotWriting
    private let reloader: any ClockWidgetTimelineReloading
    private let now: () -> Date
    private let timeZone: () -> TimeZone

    init(
        writer: any ClockWidgetSnapshotWriting = ClockWidgetSnapshotStore.appGroup(),
        reloader: any ClockWidgetTimelineReloading = WidgetCenterClockWidgetTimelineReloader(),
        now: @escaping () -> Date = { .now },
        timeZone: @escaping () -> TimeZone = { .autoupdatingCurrent }
    ) {
        self.writer = writer
        self.reloader = reloader
        self.now = now
        self.timeZone = timeZone
    }

    func publish(dashboard: Dashboard) throws {
        let snapshot = ClockWidgetSnapshot(
            dashboardID: dashboard.id,
            dashboardName: dashboard.name,
            timeZoneIdentifier: timeZone().identifier,
            publishedAt: now()
        )

        try writer.publish(snapshot)
        reloader.reloadClockWidget()
    }
}
