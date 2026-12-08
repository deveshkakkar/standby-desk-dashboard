import Foundation
import Testing
@testable import StandbyDeskDashboard

struct SharedStateStorageTests {
    @Test
    func corruptAndFuturePayloadsAreRejectedWithoutDestruction() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = WidgetUtilityStateStore(directoryURL: directory)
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
                .update({}, fallback: WidgetUtilityState(), version: { $0.version })
        }
    }
}
