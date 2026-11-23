import Foundation
import Dispatch
import Testing

@testable import StandbyDeskDashboard

struct IntegrationBoundaryTests {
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
    func log(milliliters: Double) async throws {}
    func todayTotalMilliliters() async throws -> Double { 250 }
}
