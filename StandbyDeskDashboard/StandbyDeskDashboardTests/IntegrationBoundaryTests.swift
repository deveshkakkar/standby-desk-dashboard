import Foundation
import Dispatch
import Testing
import UIKit

@testable import StandbyDeskDashboard

struct IntegrationBoundaryTests {
    @Test @MainActor
    func weatherAttributionSurvivesOfflineStoreRecreationAndRejectsInvalidMarks() throws {
        let suite = "WeatherAttribution.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let mark = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { context in
            UIColor.label.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
        let legalURL = try #require(URL(string: "https://weatherkit.apple.com/legal-attribution.html"))
        let assets = DeskWeatherAttributionAssets(darkMark: mark, lightMark: mark, legalURL: legalURL)
        try DeskWeatherAttributionStore(defaults: defaults).save(assets)
        #expect(DeskWeatherAttributionStore(defaults: defaults).load() == assets)
        #expect(throws: (any Error).self) {
            try DeskWeatherAttributionStore(defaults: defaults).save(
                DeskWeatherAttributionAssets(darkMark: Data(), lightMark: mark, legalURL: legalURL)
            )
        }
        #expect(DeskWeatherAttributionStore(defaults: defaults).load() == assets)
    }

    @Test @MainActor
    func attributionFailurePreservesThePreviousWeatherSnapshot() async throws {
        let suite = "WeatherAttributionFailure.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DeskWeatherSnapshotStore(defaults: defaults)
        let previous = DeskWeatherSnapshot.preview
        try store.save(previous)
        let service = LiveDeskWeatherService(snapshotStore: store, attributionStore: UnavailableWeatherAttribution())
        await #expect(throws: URLError.self) { _ = try await service.refresh() }
        #expect(store.load() == previous)
    }

    @Test @MainActor
    func healthWriteFailurePreservesLocalWaterAndReportsFailureCategory() async throws {
        let suite = "HealthWriteFailure.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let health = ReleaseHealthService()
        health.writeError = NSError(domain: "HealthWriteTest", code: 42)
        let local = WaterGoalStore(defaults: defaults, profile: "release")
        let result = try await IntegratedWaterLogger(healthService: health, localStore: local).log(milliliters: 250)
        #expect(result == .healthWriteFailed(domain: "HealthWriteTest", code: 42))
        #expect(local.load().total == 250)
    }

    @Test
    func weatherSummaryRequiresFreshDatedEvidence() {
        var summary = DeskWeatherSummary(locationName: "Saved", temperatureCelsius: 20, condition: "Clear", symbolName: "sun.max", hourly: [])
        #expect(summary.isStale)
        summary.updatedAt = .now
        #expect(!summary.isStale)
        summary.updatedAt = Date.now.addingTimeInterval(-3_601)
        #expect(summary.isStale)
    }

    @Test @MainActor
    func deniedConnectionRequestsNeverReportSuccess() async {
        let reminders = ReleaseRemindersService()
        let health = ReleaseHealthService()
        reminders.authorizationState = .denied
        health.authorizationState = .denied
        let model = IntegrationCenterViewModel(remindersService: reminders, healthService: health)

        await model.requestRemindersAccess()
        #expect(model.remindersState == .denied)
        #expect(model.reminders.isEmpty)
        #expect(model.message?.contains("not granted") == true)

        await model.requestHealthAccess()
        #expect(model.healthState == .denied)
        #expect(model.healthWaterMilliliters == nil)
        #expect(model.message?.contains("not granted") == true)
    }

    @Test @MainActor
    func revokingPermissionsClearsLoadedPrivateSummaries() async {
        let reminders = ReleaseRemindersService()
        let health = ReleaseHealthService()
        let model = IntegrationCenterViewModel(remindersService: reminders, healthService: health)
        await model.refreshExistingAccess()
        #expect(model.reminders.count == 1)
        #expect(model.healthWaterMilliliters == 250)

        reminders.authorizationState = .denied
        health.authorizationState = .denied
        await model.refreshExistingAccess()
        #expect(model.reminders.isEmpty)
        #expect(model.healthWaterMilliliters == nil)
        #expect(model.remindersState == .denied)
        #expect(model.healthState == .denied)
    }

    @Test func deskSessionDurationClampsToActivityKitWindow() {
        #expect(DeskSessionDuration.clamped(10) == 3_600)
        #expect(DeskSessionDuration.clamped(4 * 3_600) == 4 * 3_600)
        #expect(DeskSessionDuration.clamped(24 * 3_600) == 8 * 3_600)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(DeskSessionLifecycle.isCurrent(endsAt: now.addingTimeInterval(1), at: now))
        #expect(!DeskSessionLifecycle.isCurrent(endsAt: now, at: now))
    }

    @Test func reminderOrderingPrefersDueDateThenPriority() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let reminders = [
            DeskReminderItem(id: "c", title: "Later", dueDate: now.addingTimeInterval(60), priority: 9),
            DeskReminderItem(id: "b", title: "No Date", dueDate: nil, priority: 9),
            DeskReminderItem(id: "a", title: "Sooner", dueDate: now, priority: 1)
        ]
        #expect(DeskReminderOrdering.ordered(reminders).map(\.id) == ["a", "c", "b"])
        #expect(DeskReminderOrdering.ordered(reminders, limit: 2).count == 2)
    }

    @Test @MainActor func reminderFetchBridgeAcceptsBackgroundQueueCompletion() async {
        let expected = DeskReminderItem(id: "queue", title: "Background", dueDate: nil, priority: 0)
        let queue = DispatchQueue(label: "IntegrationBoundaryTests.reminders")

        let reminders = await ReminderFetchBridge.wait { completion in
            queue.async {
                completion([expected])
            }
        }

        #expect(reminders == [expected])
    }

    @Test func weatherSnapshotRejectsCorruptAndStaleData() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let suite = "IntegrationBoundaryTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DeskWeatherSnapshotStore(defaults: defaults)
        let snapshot = DeskWeatherSnapshot(
            locationName: "Desk",
            temperatureCelsius: 20,
            condition: "Clear",
            symbolName: "sun.max.fill",
            hourly: [],
            updatedAt: now
        )
        try store.save(snapshot)
        #expect(store.load() == snapshot)
        #expect(snapshot.isFresh(at: now.addingTimeInterval(3_599)))
        #expect(!snapshot.isFresh(at: now.addingTimeInterval(3_601)))
        #expect(snapshot.activitySummary(at: now) == "Weather snapshot in app")
        #expect(snapshot.activitySummary(at: now.addingTimeInterval(3_601)) == "Weather needs refresh")
        defaults.set(Data("bad".utf8), forKey: "integration.weather.snapshot.v1")
        #expect(store.load() == nil)
    }

    @Test func integrationDeepLinksResolveToIntegrationTab() {
        #expect(
            StandbyDeskURLRoute.resolve(URL(string: "standbydesk://integrations/weather")!)
                == .integrations
        )
        #expect(
            StandbyDeskURLRoute.resolve(URL(string: "standbydesk://integrations/desk-session")!)
                == .integrations
        )
        #expect(
            StandbyDeskURLRoute.resolve(URL(string: "standbydesk://screens")!) == .screens
        )
    }
}

@MainActor
private final class ReleaseRemindersService: RemindersIntegrating {
    var authorizationState: IntegrationAuthorizationState = .authorized
    func requestAccess() async throws -> Bool { authorizationState == .authorized }
    func incompleteReminders() async throws -> [DeskReminderItem] {
        [DeskReminderItem(id: "private", title: "Private reminder", dueDate: nil, priority: 0)]
    }
    func complete(id: String) throws {}
}

@MainActor
private final class ReleaseHealthService: HealthWaterIntegrating {
    var authorizationState: IntegrationAuthorizationState = .authorized
    func requestAccess() async throws {}
    var writeError: NSError?
    func log(milliliters: Double) async throws {
        if let writeError { throw writeError }
    }
    func todayTotalMilliliters() async throws -> Double { 250 }
}

@MainActor
private struct UnavailableWeatherAttribution: DeskWeatherAttributionProviding {
    func load() -> DeskWeatherAttributionAssets? { nil }
    func refresh() async throws -> DeskWeatherAttributionAssets { throw URLError(.notConnectedToInternet) }
}
