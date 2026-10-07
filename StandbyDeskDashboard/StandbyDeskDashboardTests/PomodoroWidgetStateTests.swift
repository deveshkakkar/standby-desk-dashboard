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
}
