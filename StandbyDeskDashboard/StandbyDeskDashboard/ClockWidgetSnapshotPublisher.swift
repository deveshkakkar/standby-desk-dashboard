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

struct PendingClockSnapshotDeletionStore {
    static let storageKey = "pending-clock-snapshot-deletions-v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    @discardableResult
    func record(_ dashboardID: UUID) -> Bool {
        var identifiers = pendingIdentifiers()
        let inserted = identifiers.insert(dashboardID).inserted
        defaults.set(identifiers.map(\.uuidString).sorted(), forKey: Self.storageKey)
        return inserted
    }

    func clear(_ dashboardID: UUID) {
        var identifiers = pendingIdentifiers()
        identifiers.remove(dashboardID)
        defaults.set(identifiers.map(\.uuidString).sorted(), forKey: Self.storageKey)
    }

    func pendingIdentifiers() -> Set<UUID> {
        let values = defaults.stringArray(forKey: Self.storageKey) ?? []
        return Set(values.compactMap(UUID.init(uuidString:)))
    }
}

struct PendingClockSnapshotPublicationStore {
    static let storageKey = "pending-clock-snapshot-publications-v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func record(_ dashboardID: UUID) {
        var identifiers = pendingIdentifiers()
        identifiers.insert(dashboardID)
        defaults.set(identifiers.map(\.uuidString).sorted(), forKey: Self.storageKey)
    }

    func clear(_ dashboardID: UUID) {
        var identifiers = pendingIdentifiers()
        identifiers.remove(dashboardID)
        defaults.set(identifiers.map(\.uuidString).sorted(), forKey: Self.storageKey)
    }

    func pendingIdentifiers() -> Set<UUID> {
        let values = defaults.stringArray(forKey: Self.storageKey) ?? []
        return Set(values.compactMap(UUID.init(uuidString:)))
    }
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
