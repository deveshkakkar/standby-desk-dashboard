import Foundation
import Testing
@testable import StandbyDeskDashboard

struct ClockWidgetSnapshotPublisherTests {
    @Test
    func publisherMapsDashboardThenRequestsReload() throws {
        let writer = RecordingSnapshotWriter()
        let reloader = RecordingTimelineReloader()
        let publishedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let dashboardID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let dashboard = Dashboard(id: dashboardID, name: "Deep Work", createdAt: publishedAt)
        let publisher = AppClockWidgetSnapshotPublisher(
            writer: writer,
            deleter: RecordingSnapshotDeleter(),
            reloader: reloader,
            now: { publishedAt },
            timeZone: { TimeZone(identifier: "America/Los_Angeles")! }
        )

        try publisher.publish(dashboard: dashboard)

        #expect(
            writer.snapshot == ClockWidgetSnapshot(
                dashboardID: dashboardID,
                dashboardName: "Deep Work",
                timeZoneIdentifier: "America/Los_Angeles",
                publishedAt: publishedAt
            )
        )
        #expect(reloader.reloadCount == 1)
    }

    @Test
    func removingDashboardDeletesSnapshotThenRequestsReload() throws {
        let writer = RecordingSnapshotWriter()
        let deleter = RecordingSnapshotDeleter()
        let reloader = RecordingTimelineReloader()
        let dashboardID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let publisher = AppClockWidgetSnapshotPublisher(
            writer: writer,
            deleter: deleter,
            reloader: reloader
        )

        try publisher.remove(dashboard: Dashboard(id: dashboardID, name: "Deep Work"))

        #expect(deleter.deletedDashboardID == dashboardID)
        #expect(reloader.reloadCount == 1)
    }

    @Test
    func publisherDoesNotReloadWhenSnapshotWriteFails() {
        let reloader = RecordingTimelineReloader()
        let publisher = AppClockWidgetSnapshotPublisher(
            writer: FailingSnapshotWriter(),
            reloader: reloader
        )

        #expect(throws: SnapshotWriteError.self) {
            try publisher.publish(dashboard: Dashboard(name: "Deep Work"))
        }
        #expect(reloader.reloadCount == 0)
    }

    @Test
    func publisherRejectsDashboardWithoutRepairedIdentifier() {
        let dashboard = Dashboard(name: "Legacy")
        dashboard.id = nil

        #expect(throws: ClockWidgetSnapshotPublishingError.self) {
            try AppClockWidgetSnapshotPublisher().publish(dashboard: dashboard)
        }
    }

    @Test
    func dashboardTimeZoneOverridesCurrentSystemTimeZone() throws {
        let writer = RecordingSnapshotWriter()
        let publisher = AppClockWidgetSnapshotPublisher(
            writer: writer,
            deleter: RecordingSnapshotDeleter(),
            reloader: RecordingTimelineReloader(),
            timeZone: { TimeZone(identifier: "America/Los_Angeles")! }
        )
        let dashboard = Dashboard(
            name: "UTC Desk",
            timeZoneIdentifier: "UTC"
        )

        try publisher.publish(dashboard: dashboard)

        #expect(writer.snapshot?.timeZoneIdentifier == "UTC")
    }
}

private final class RecordingSnapshotWriter: ClockWidgetSnapshotWriting {
    private(set) var snapshot: ClockWidgetSnapshot?

    func publish(_ snapshot: ClockWidgetSnapshot) throws {
        self.snapshot = snapshot
    }
}

private final class RecordingTimelineReloader: ClockWidgetTimelineReloading {
    private(set) var reloadCount = 0

    func reloadClockWidget() {
        reloadCount += 1
    }
}

private final class RecordingSnapshotDeleter: ClockWidgetSnapshotDeleting {
    private(set) var deletedDashboardID: UUID?

    func delete(dashboardID: UUID) throws {
        deletedDashboardID = dashboardID
    }
}

private enum SnapshotWriteError: Error {
    case failed
}

private struct FailingSnapshotWriter: ClockWidgetSnapshotWriting {
    func publish(_ snapshot: ClockWidgetSnapshot) throws {
        throw SnapshotWriteError.failed
    }
}
