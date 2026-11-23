import Foundation
import Testing
@testable import StandbyDeskDashboard

struct ClockWidgetSnapshotTests {
    @Test
    func versionOneFixtureDecodes() throws {
        let fixtureURL = try #require(
            Bundle(for: BundleToken.self).url(
                forResource: "ClockWidgetSnapshot-v1",
                withExtension: "json"
            )
        )
        let data = try Data(contentsOf: fixtureURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let snapshot = try decoder.decode(ClockWidgetSnapshot.self, from: data)

        #expect(snapshot.schemaVersion == 1)
        #expect(snapshot.dashboardName == "Deep Work")
        #expect(snapshot.timeZoneIdentifier == "America/Los_Angeles")
    }

    @Test
    func storeRoundTripsSnapshotAtomically() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = ClockWidgetSnapshotStore(directoryURL: directory)
        let snapshot = ClockWidgetSnapshot(
            dashboardID: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            dashboardName: "Deep Work",
            timeZoneIdentifier: "America/Los_Angeles",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )

        try store.publish(snapshot)

        #expect(store.load() == .snapshot(snapshot))
        #expect(store.load(dashboardID: snapshot.dashboardID) == .snapshot(snapshot))
        #expect(
            store.availableDashboards() == [
                ClockWidgetDashboardReference(
                    id: snapshot.dashboardID,
                    name: snapshot.dashboardName,
                    publishedAt: snapshot.publishedAt
                )
            ]
        )
    }

    @Test
    func storeKeepsSnapshotsAddressableByDashboard() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = ClockWidgetSnapshot(
            dashboardID: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            dashboardName: "Deep Work",
            timeZoneIdentifier: "America/Los_Angeles",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let second = ClockWidgetSnapshot(
            dashboardID: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            dashboardName: "Meeting Mode",
            timeZoneIdentifier: "America/New_York",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )
        let store = ClockWidgetSnapshotStore(directoryURL: directory)

        try store.publish(first)
        try store.publish(second)

        let corruptNeighbor = directory
            .appendingPathComponent(ClockWidgetSnapshotStore.snapshotsDirectoryName, isDirectory: true)
            .appendingPathComponent("corrupt.json")
        try Data("not-json".utf8).write(to: corruptNeighbor)

        #expect(store.load(dashboardID: first.dashboardID) == .snapshot(first))
        #expect(store.load(dashboardID: second.dashboardID) == .snapshot(second))
        #expect(store.load() == .snapshot(second))
        #expect(store.availableDashboards().count == 2)
    }

    @Test
    func storeClassifiesMissingCorruptAndUnsupportedSnapshots() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let store = ClockWidgetSnapshotStore(directoryURL: directory)
        #expect(store.load() == .missing)

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let dashboardID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let snapshotsDirectory = directory.appendingPathComponent(
            ClockWidgetSnapshotStore.snapshotsDirectoryName,
            isDirectory: true
        )
        try FileManager.default.createDirectory(
            at: snapshotsDirectory,
            withIntermediateDirectories: true
        )
        let fileURL = snapshotsDirectory.appendingPathComponent(
            "\(dashboardID.uuidString.lowercased()).json"
        )
        try Data("not-json".utf8).write(to: fileURL)
        #expect(store.load(dashboardID: dashboardID) == .corrupt)

        try Data("{\"schemaVersion\":999}".utf8).write(to: fileURL)
        #expect(store.load(dashboardID: dashboardID) == .unsupportedVersion(999))
    }

    @Test
    func deletingDashboardSnapshotLeavesOtherSnapshotsAvailable() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = ClockWidgetSnapshot(
            dashboardID: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            dashboardName: "Deep Work",
            timeZoneIdentifier: "America/Los_Angeles",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let second = ClockWidgetSnapshot(
            dashboardID: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            dashboardName: "Meeting Mode",
            timeZoneIdentifier: "America/New_York",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_100)
        )
        let store = ClockWidgetSnapshotStore(directoryURL: directory)
        try store.publish(first)
        try store.publish(second)

        try store.delete(dashboardID: first.dashboardID)

        #expect(store.load(dashboardID: first.dashboardID) == .missing)
        #expect(store.load(dashboardID: second.dashboardID) == .snapshot(second))
        #expect(store.availableDashboards().map(\.id) == [second.dashboardID])
    }
}

private final class BundleToken: NSObject {}
