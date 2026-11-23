import Foundation
import Testing
@testable import StandbyDeskDashboard

struct WidgetInteractionStateTests {
    @Test
    func unavailableSharedStorageRejectsMutations() {
        let store = WidgetInteractionStateStore(defaults: nil)
        #expect(throws: (any Error).self) {
            try store.toggleTask("Review release")
        }
    }

    @Test
    func taskCompletionTogglesAndResetsOnNextDay() throws {
        let suiteName = "WidgetInteractionStateTests.tasks.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WidgetInteractionStateStore(defaults: defaults)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7)))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))

        try store.toggleTask("Ship the widget", on: today, calendar: calendar)
        #expect(store.isTaskComplete("Ship the widget", on: today, calendar: calendar))
        #expect(!store.isTaskComplete("Ship the widget", on: tomorrow, calendar: calendar))

        try store.toggleTask("Ship the widget", on: today, calendar: calendar)
        #expect(!store.isTaskComplete("Ship the widget", on: today, calendar: calendar))
    }

    @Test
    func habitStreakCountsConsecutiveDaysAndAllowsUndo() throws {
        let suiteName = "WidgetInteractionStateTests.habits.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = WidgetInteractionStateStore(defaults: defaults)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7)))
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))

        try store.toggleHabit("Read", on: yesterday, calendar: calendar)
        try store.toggleHabit("Read", on: today, calendar: calendar)
        #expect(store.habitStreak("Read", through: today, calendar: calendar) == 2)
        #expect(store.isHabitComplete("Read", on: today, calendar: calendar))

        try store.toggleHabit("Read", on: today, calendar: calendar)
        #expect(store.habitStreak("Read", through: today, calendar: calendar) == 1)
        #expect(!store.isHabitComplete("Read", on: today, calendar: calendar))
    }
}
