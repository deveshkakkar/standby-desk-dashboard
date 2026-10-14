import Foundation
import Testing
@testable import StandbyDeskDashboard

struct PomodoroWidgetStateTests {
    @Test
    func toggleStartsPausesAndResumesFromWallClockTime() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState.fallback

        state.toggle(at: start)
        #expect(state.status == .running)
        #expect(state.endDate == start.addingTimeInterval(25 * 60))

        state.toggle(at: start.addingTimeInterval(90))
        #expect(state.status == .paused)
        #expect(state.remainingSeconds == 24 * 60 - 30)
        #expect(state.endDate == nil)

        state.toggle(at: start.addingTimeInterval(120))
        #expect(state.status == .running)
        #expect(state.endDate == start.addingTimeInterval(120 + 24 * 60 - 30))
    }

    @Test
    func elapsedWorkSessionTransitionsToBreak() {
        let end = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState(
            phase: .work,
            status: .running,
            remainingSeconds: 25 * 60,
            endDate: end
        )

        state.reconcile(at: end)

        #expect(state.phase == .breakTime)
        #expect(state.status == .idle)
        #expect(state.remainingSeconds == 5 * 60)
        #expect(state.endDate == nil)
    }

    @Test
    func resetAlwaysReturnsToIdleWorkSession() {
        var state = PomodoroWidgetState(
            phase: .breakTime,
            status: .paused,
            remainingSeconds: 42,
            endDate: nil
        )

        state.reset()

        #expect(state == .fallback)
    }

    @Test
    func customDurationsDriveResetAndPhaseTransitions() {
        let end = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState.fallback

        state.configure(focusMinutes: 50, breakMinutes: 10)
        #expect(state.remainingSeconds == 50 * 60)
        #expect(state.focusMinutes == 50)
        #expect(state.breakMinutes == 10)

        state.status = .running
        state.endDate = end
        state.reconcile(at: end)

        #expect(state.phase == .breakTime)
        #expect(state.remainingSeconds == 10 * 60)

        state.reset()
        #expect(state.phase == .work)
        #expect(state.remainingSeconds == 50 * 60)
    }

    @Test
    func durationConfigurationIsClampedToSupportedBounds() {
        var state = PomodoroWidgetState.fallback

        state.configure(focusMinutes: 1, breakMinutes: 90)

        #expect(state.focusMinutes == 5)
        #expect(state.breakMinutes == 60)
    }

    @Test
    func versionOnePayloadMigratesWithDefaultDurations() throws {
        let payload = Data(
            #"{"version":1,"phase":"work","status":"idle","remainingSeconds":1200}"#.utf8
        )

        let state = try JSONDecoder().decode(PomodoroWidgetState.self, from: payload)

        #expect(state.version == 1)
        #expect(state.focusMinutes == 25)
        #expect(state.breakMinutes == 5)
        #expect(state.remainingSeconds == 1200)
    }

    @Test
    func configuredDurationsPersistThroughTheSharedStateStore() throws {
        let suiteName = "PomodoroWidgetStateTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = PomodoroWidgetStateStore(defaults: defaults)
        var state = PomodoroWidgetState.fallback
        state.configure(focusMinutes: 45, breakMinutes: 12)

        try store.save(state)
        let loaded = store.load()

        #expect(loaded.focusMinutes == 45)
        #expect(loaded.breakMinutes == 12)
        #expect(loaded.remainingSeconds == 45 * 60)
    }
}
