import Foundation
import Testing
@testable import StandbyDeskDashboard

struct SharedStateStorageTests {
    @Test
    func corruptAndFuturePayloadsAreRejectedWithoutDestruction() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("widget-utility-state-v2.json")
        try Data("broken".utf8).write(to: url)
        #expect(throws: SharedStateStorageError.corruptData) {
            try SharedStateStorage<WidgetUtilityState>(key: "widget-utility-state-v2", currentVersion: 2, directoryURL: directory).read(version: { $0.version })
        }
        var future = WidgetUtilityState()
        future.version = 99
        let bytes = try JSONEncoder().encode(future)
        try bytes.write(to: url, options: .atomic)
        #expect(throws: SharedStateStorageError.unsupportedVersion(99)) {
            try SharedStateStorage<WidgetUtilityState>(key: "widget-utility-state-v2", currentVersion: 2, directoryURL: directory).read(version: { $0.version })
        }
        #expect(try Data(contentsOf: url) == bytes)
    }

    @Test
    func legacyDefaultsMigrateOnFirstMutationAndRemainAvailable() throws {
        let name = "SharedStateStorageTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var legacy = WidgetUtilityState()
        legacy.counters["water"] = WidgetCounterRecord(count: 4)
        defaults.set(try JSONEncoder().encode(legacy), forKey: "widget-utility-state-v2")
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = WidgetUtilityStateStore(directoryURL: directory, legacyDefaults: defaults)
        try store.updateCounter(for: "water", step: 1, operation: .increment)
        #expect(store.counter(for: "water").count == 5)
        #expect(defaults.data(forKey: "widget-utility-state-v2") != nil)
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("widget-utility-state-v2.json").path))
    }

    @Test
    func unavailableStoragePropagates() {
        #expect(throws: SharedStateStorageError.unavailable) {
            try SharedStateStorage<WidgetUtilityState>(key: "missing", currentVersion: 2, defaults: nil)
                .update({ _ in }, fallback: WidgetUtilityState(), version: { $0.version })
        }
    }
}

struct SharedStateTransactionTests {
    private struct Aborted: Error {}

    @Test func rejectedMutationsPreserveOriginalBytes() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("widget-utility-state-v2.json")
        let store = WidgetUtilityStateStore(directoryURL: directory)
        for bytes in [Data("broken".utf8), Data(#"{"version":99,"newPayload":true}"#.utf8)] {
            try bytes.write(to: url, options: .atomic)
            #expect(throws: (any Error).self) {
                try store.updateCounter(for: "shared", step: 1, operation: .increment)
            }
            #expect(try Data(contentsOf: url) == bytes)
        }
    }

    @Test func migrationDoesNotReplayStaleDefaultsAndAbortedTransactionDoesNotWrite() throws {
        let name = "SharedTransactionTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        var legacy = WidgetUtilityState()
        legacy.counters["water"] = WidgetCounterRecord(count: 4)
        defaults.set(try JSONEncoder().encode(legacy), forKey: "widget-utility-state-v2")
        let store = WidgetUtilityStateStore(directoryURL: directory, legacyDefaults: defaults)
        try store.updateCounter(for: "water", step: 1, operation: .increment)
        legacy.counters["water"] = WidgetCounterRecord(count: 99)
        defaults.set(try JSONEncoder().encode(legacy), forKey: "widget-utility-state-v2")
        try WidgetUtilityStateStore(directoryURL: directory, legacyDefaults: defaults)
            .updateCounter(for: "water", step: 1, operation: .increment)
        #expect(store.counter(for: "water").count == 6)
        let url = directory.appendingPathComponent("widget-utility-state-v2.json")
        let before = try Data(contentsOf: url)
        let storage = SharedStateStorage<WidgetUtilityState>(
            key: "widget-utility-state-v2", currentVersion: 2, directoryURL: directory)
        #expect(throws: Aborted.self) {
            try storage.update({ state in
                state.counters.removeAll()
                throw Aborted()
            }, fallback: WidgetUtilityState(), version: { $0.version })
        }
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func recordsReconcileInsideMutationAtDeterministicBoundaries() throws {
        let name = "SharedRolloverTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let previous = Date(timeIntervalSince1970: 1_699_920_000)
        let next = previous.addingTimeInterval(32 * 86_400)
        let medication = MedicationCheckStore(defaults: defaults, calendar: calendar)
        try medication.update(default: MedicationCheckState(), at: previous) { $0.taken = true }
        let current = try medication.update(default: MedicationCheckState(), at: next) { _ in }
        #expect(!current.taken)
        #expect(current.dayKey == FeatureCalendar.dayKey(next, calendar: calendar))
        let expense = QuickExpenseStore(defaults: defaults, calendar: calendar)
        try expense.update(default: QuickExpenseState(), at: previous) {
            $0.expenses.append(ExpenseRecord(amount: 5, date: previous))
        }
        let monthly = try expense.update(default: QuickExpenseState(), at: next) {
            $0.expenses.append(ExpenseRecord(amount: 3, date: next))
        }
        #expect(monthly.spent == 3)
        #expect(monthly.monthKey == FeatureCalendar.monthKey(next, calendar: calendar))
    }
}
