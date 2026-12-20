import Foundation
import Dispatch
import Testing
@testable import StandbyDeskDashboard

struct PomodoroWidgetStateTests {
    @Test
    func anEarlierTimelineTickCannotAddASecondWhenResuming() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var timer = PomodoroWidgetState.fallback
        timer.toggle(at: start)
        #expect(timer.resolvedRemainingSeconds(at: start.addingTimeInterval(-0.5)) == 1500)
        timer.toggle(at: start.addingTimeInterval(27))
        #expect(timer.remainingSeconds == 1473)
        let resume = start.addingTimeInterval(60)
        timer.toggle(at: resume)
        #expect(timer.resolvedRemainingSeconds(at: resume.addingTimeInterval(-0.3)) == 1473)
        #expect(timer.resolvedRemainingSeconds(at: resume.addingTimeInterval(1)) == 1472)
    }

    @Test
    func diagnosticsDistinguishFirstUseCorruptionAndFutureVersions() throws {
        let suite = "PomodoroDiagnostics.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = PomodoroWidgetStateStore(defaults: defaults)
        #expect(store.diagnosticLoad() == .success(.fallback))
        #expect(PomodoroWidgetStateStore(defaults: nil).diagnosticLoad() == .failure(.appGroupUnavailable))
        defaults.set(Data("broken".utf8), forKey: "pomodoro-widget-state-v1")
        #expect(store.diagnosticLoad() == .failure(.corruptData))
        #expect(throws: PomodoroWidgetStateStoreError.corruptData) { try store.update { $0.reset() } }
        var future = PomodoroWidgetState.fallback
        future.version += 1
        let data = try JSONEncoder().encode(future)
        defaults.set(data, forKey: "pomodoro-widget-state-v1")
        #expect(store.diagnosticLoad() == .failure(.unsupportedVersion(future.version)))
        #expect(throws: PomodoroWidgetStateStoreError.unsupportedVersion(future.version)) {
            try store.update { $0.reset() }
        }
        #expect(defaults.data(forKey: "pomodoro-widget-state-v1") == data)
    }

    @Test
    func recoveryRechecksTheFileBeforeReplacingCorruptData() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("state.json")
        let store = PomodoroWidgetStateStore(directoryURL: directory)
        try Data("broken".utf8).write(to: file)
        #expect(store.diagnosticLoad() == .failure(.corruptData))

        let future = PomodoroWidgetState.schemaVersion + 1
        let data = Data(#"{"version":\#(future),"phase":"newPhase"}"#.utf8)
        try data.write(to: file)
        #expect(store.diagnosticLoad() == .failure(.unsupportedVersion(future)))
        #expect(throws: PomodoroWidgetStateStoreError.unsupportedVersion(future)) {
            try store.recoverCorruptTimer()
        }
        #expect(try Data(contentsOf: file) == data)

        try Data("broken".utf8).write(to: file)
        try store.recoverCorruptTimer()
        #expect(store.diagnosticLoad() == .success(.fallback))
        try store.update { $0.completedFocusSessions = 2 }
        try store.recoverCorruptTimer()
        #expect(try store.loadForMutation().completedFocusSessions == 2)
    }

    @Test
    func backgroundedFocusCompletesOnceAcrossAppAndWidget() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let app = PomodoroWidgetStateStore(directoryURL: directory)
        try app.update { $0.toggle(at: start) }
        let widget = PomodoroWidgetStateStore(directoryURL: directory)
        let deadline = start.addingTimeInterval(25 * 60)
        #expect(try widget.diagnosticLoad(at: deadline.addingTimeInterval(-1)).get().phase == .work)
        let elapsed = try widget.diagnosticLoad(at: deadline).get()
        #expect(elapsed.phase == .breakTime)
        #expect(elapsed.status == .idle)
        #expect(elapsed.completedFocusSessions == 1)
        let wake = deadline.addingTimeInterval(90)
        #expect(try app.update { $0.reconcile(at: wake) } == elapsed)
        #expect(try widget.loadForMutation() == elapsed)
    }

    @Test
    func atomicStoreMigratesLegacyStateAndSerializesIndependentWriters() throws {
        let suite = "PomodoroMigration.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var legacy = PomodoroWidgetState.fallback
        legacy.completedFocusSessions = 3
        try PomodoroWidgetStateStore(defaults: defaults).save(legacy)
        let store = PomodoroWidgetStateStore(directoryURL: directory, legacyDefaults: defaults)
        try store.update { $0.completedFocusSessions += 1 }
        #expect(store.load().completedFocusSessions == 4)
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("state.json").path))
        DispatchQueue.concurrentPerform(iterations: 25) { _ in
            do {
                try PomodoroWidgetStateStore(directoryURL: directory).update { $0.completedFocusSessions += 1 }
            } catch { Issue.record(error) }
        }
        #expect(PomodoroWidgetStateStore(directoryURL: directory).load().completedFocusSessions == 29)
    }

    @Test
    func unavailableSharedStorageThrowsInsteadOfReportingSuccess() {
        let store = PomodoroWidgetStateStore(defaults: nil)
        #expect(throws: (any Error).self) {
            try store.save(.fallback)
        }
    }

    @Test
    func savedTimerSurvivesStoreRecreation() throws {
        let suite = "PomodoroReleaseTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState.fallback
        state.toggle(at: start)
        try PomodoroWidgetStateStore(defaults: defaults).save(state)

        let recreated = PomodoroWidgetStateStore(defaults: UserDefaults(suiteName: suite))
        let loaded = recreated.load(at: start.addingTimeInterval(90))
        #expect(loaded.status == .running)
        #expect(loaded.resolvedRemainingSeconds(at: start.addingTimeInterval(90)) == 1_410)
    }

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
        var state = PomodoroWidgetState(completedFocusSessions: 3)

        state.configure(
            focusMinutes: 1,
            breakMinutes: 90,
            longBreakMinutes: 5,
            focusSessionsBeforeLongBreak: 10
        )

        #expect(state.focusMinutes == 5)
        #expect(state.breakMinutes == 60)
        #expect(state.longBreakMinutes == 10)
        #expect(state.focusSessionsBeforeLongBreak == 6)
        #expect(state.completedFocusSessions == 0)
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
        #expect(state.longBreakMinutes == 15)
        #expect(state.focusSessionsBeforeLongBreak == 4)
        #expect(!state.autoStartNextInterval)
        #expect(state.completedFocusSessions == 0)
        #expect(state.remainingSeconds == 1200)
    }

    @Test
    func configuredDurationsPersistThroughTheSharedStateStore() throws {
        let suiteName = "PomodoroWidgetStateTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = PomodoroWidgetStateStore(defaults: defaults)
        var state = PomodoroWidgetState.fallback
        state.configure(
            focusMinutes: 45,
            breakMinutes: 12,
            autoStartNextInterval: true,
            longBreakMinutes: 20,
            focusSessionsBeforeLongBreak: 3
        )

        try store.save(state)
        let loaded = store.load()

        #expect(loaded.focusMinutes == 45)
        #expect(loaded.breakMinutes == 12)
        #expect(loaded.autoStartNextInterval)
        #expect(loaded.longBreakMinutes == 20)
        #expect(loaded.focusSessionsBeforeLongBreak == 3)
        #expect(loaded.remainingSeconds == 45 * 60)
    }

    @Test
    func autoStartAnchorsNextIntervalToPreviousDeadline() {
        let end = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState(
            phase: .work,
            status: .running,
            remainingSeconds: 5 * 60,
            endDate: end,
            focusDurationSeconds: 5 * 60,
            breakDurationSeconds: 60,
            autoStartNextInterval: true
        )

        state.reconcile(at: end)

        #expect(state.phase == .breakTime)
        #expect(state.status == .running)
        #expect(state.endDate == end.addingTimeInterval(60))
        #expect(state.completedFocusSessions == 1)
    }

    @Test
    func fourthCompletedFocusStartsConfiguredLongBreak() {
        let end = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState(
            phase: .work,
            status: .running,
            remainingSeconds: 25 * 60,
            endDate: end,
            longBreakDurationSeconds: 20 * 60,
            focusSessionsBeforeLongBreak: 4,
            completedFocusSessions: 3
        )

        state.reconcile(at: end)

        #expect(state.phase == .longBreak)
        #expect(state.status == .idle)
        #expect(state.remainingSeconds == 20 * 60)
        #expect(state.completedFocusSessions == 4)
    }

    @Test
    func skipAdvancesOneIntervalWithoutCountingIncompleteFocus() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState(completedFocusSessions: 3)

        state.skip(at: now)
        #expect(state.phase == .breakTime)
        #expect(state.status == .idle)
        #expect(state.completedFocusSessions == 3)

        state.skip(at: now)
        #expect(state.phase == .work)
        #expect(state.completedFocusSessions == 3)
    }

    @Test
    func reconciliationCatchesUpAcrossMultipleAutoStartedIntervals() {
        let firstEnd = Date(timeIntervalSince1970: 1_700_000_000)
        var state = PomodoroWidgetState(
            phase: .work,
            status: .running,
            remainingSeconds: 5 * 60,
            endDate: firstEnd,
            focusDurationSeconds: 5 * 60,
            breakDurationSeconds: 60,
            autoStartNextInterval: true
        )

        state.reconcile(at: firstEnd.addingTimeInterval(6 * 60))

        #expect(state.phase == .breakTime)
        #expect(state.status == .running)
        #expect(state.completedFocusSessions == 2)
        #expect(state.endDate == firstEnd.addingTimeInterval(7 * 60))
    }
}
