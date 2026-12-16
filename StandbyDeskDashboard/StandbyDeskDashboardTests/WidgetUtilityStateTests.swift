import Foundation
import Testing
@testable import StandbyDeskDashboard

struct WidgetUtilityStateTests {
    @Test
    func unavailableSharedStorageRejectsMutations() {
        let store = WidgetUtilityStateStore(defaults: nil)
        #expect(throws: (any Error).self) {
            try store.updateCounter(for: "Test", step: 1, operation: .increment)
        }
    }

    private func makeStore(_ suffix: String = UUID().uuidString) throws -> (WidgetUtilityStateStore, UserDefaults, String) {
        let name = "WidgetUtilityStateTests.\(suffix)"
        let defaults = try #require(UserDefaults(suiteName: name))
        return (WidgetUtilityStateStore(defaults: defaults), defaults, name)
    }

    @Test
    func counterMutationsClampAtZeroAndUsePositiveStep() throws {
        let (store, defaults, name) = try makeStore()
        defer { defaults.removePersistentDomain(forName: name) }
        try store.updateCounter(for: "  Water  ", step: 2, operation: .increment)
        try store.updateCounter(for: "water", step: 2, operation: .decrement)
        #expect(store.counter(for: "WATER").count == 0)
        try store.updateCounter(for: "water", step: 0, operation: .increment)
        #expect(store.counter(for: "water").count == 1)
        try store.updateCounter(for: "water", step: 1, operation: .reset)
        #expect(store.counter(for: "water").count == 0)
    }

    @Test
    func lastDonePersistsAndClears() throws {
        let (store, defaults, name) = try makeStore()
        defer { defaults.removePersistentDomain(forName: name) }
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try store.setLastDone(for: "Filter", date: date)
        #expect(store.lastDone(for: " filter ").completedAt == date)
        try store.setLastDone(for: "FILTER", date: nil)
        #expect(store.lastDone(for: "filter").completedAt == nil)
    }

    @Test
    func routineTogglesAndResetsAcrossLocalDays() throws {
        let (store, defaults, name) = try makeStore()
        defer { defaults.removePersistentDomain(forName: name) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 8)))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let items = ["Drink water", "Review priorities"]
        try store.toggleRoutineItem("Drink water", title: "Morning", items: items, date: today, calendar: calendar)
        #expect(store.routine(for: " morning ", items: items, date: today, calendar: calendar).completedKeys.contains("drink water"))
        #expect(store.routine(for: "morning", items: items, date: tomorrow, calendar: calendar).completedKeys.isEmpty)
        try store.toggleRoutineItem("Drink water", title: "Morning", items: items, date: today, calendar: calendar)
        try store.resetRoutine(title: "Morning", date: today, calendar: calendar)
        #expect(store.routine(for: "Morning", items: items, date: today, calendar: calendar).completedKeys.isEmpty)
    }

    @Test
    func keyNormalizationAndLauncherURLRulesAreStable() {
        #expect(WidgetUtilityStateStore.normalizedKey("  Café   Water ") == "cafe water")
        #expect(WidgetDestinationURL.normalized("https://example.com")?.scheme == "https")
        #expect(WidgetDestinationURL.normalized("myapp://open")?.scheme == "myapp")
        #expect(WidgetDestinationURL.normalized("shortcuts://run-shortcut?name=Focus") != nil)
        #expect(WidgetDestinationURL.normalized("file:///etc/passwd") == nil)
        #expect(WidgetDestinationURL.normalized("javascript:alert(1)") == nil)
        #expect(WidgetDestinationURL.normalized("data:text/plain,hello") == nil)
        #expect(WidgetDestinationURL.normalized("example.com") == nil)
    }
}
