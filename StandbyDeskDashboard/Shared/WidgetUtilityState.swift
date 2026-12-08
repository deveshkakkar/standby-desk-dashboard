import Foundation

struct WidgetCounterRecord: Codable, Equatable {
    var count: Int = 0
    var updatedAt: Date = .now
}

struct WidgetLastDoneRecord: Codable, Equatable {
    var completedAt: Date?
}

struct WidgetRoutineRecord: Codable, Equatable {
    var dayKey: String
    var completedKeys: Set<String>
}

struct WidgetUtilityState: Codable, Equatable {
    static let schemaVersion = 2
    var version = schemaVersion
    var counters: [String: WidgetCounterRecord] = [:]
    var lastDone: [String: WidgetLastDoneRecord] = [:]
    var routines: [String: WidgetRoutineRecord] = [:]
}

enum WidgetUtilityStateStoreError: Error {
    case appGroupUnavailable
}

struct WidgetUtilityStateStore {
    private static let storageKey = "widget-utility-state-v2"
    private let defaults: UserDefaults?
    private let directoryURL: URL?

    init(defaults: UserDefaults? = UserDefaults(suiteName: AppGroupIdentifiers.primary)) {
        self.defaults = defaults
        directoryURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary)?.appendingPathComponent("WidgetUtility", isDirectory: true)
    }

    init(directoryURL: URL, legacyDefaults: UserDefaults? = nil) {
        defaults = legacyDefaults
        self.directoryURL = directoryURL
    }

    static func normalizedKey(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    func counter(for label: String) -> WidgetCounterRecord {
        load().counters[Self.normalizedKey(label)] ?? WidgetCounterRecord()
    }

    func updateCounter(for label: String, step: Int, goal: Int = 0, operation: CounterOperation) throws {
        _ = try storage.update({ state in
            let key = Self.normalizedKey(label)
            var record = state.counters[key] ?? WidgetCounterRecord()
            switch operation { case .increment: record.count += max(1, step); case .decrement: record.count = max(0, record.count - max(1, step)); case .reset: record.count = 0 }
            if goal > 0 { record.count = max(0, record.count) }
            record.updatedAt = .now
            state.counters[key] = record
        }, fallback: WidgetUtilityState(), version: { $0.version })
    }

    func lastDone(for activity: String) -> WidgetLastDoneRecord {
        load().lastDone[Self.normalizedKey(activity)] ?? WidgetLastDoneRecord(completedAt: nil)
    }

    func setLastDone(for activity: String, date: Date?) throws {
        _ = try storage.update({ $0.lastDone[Self.normalizedKey(activity)] = WidgetLastDoneRecord(completedAt: date) }, fallback: WidgetUtilityState(), version: { $0.version })
    }

    func routine(for title: String, items: [String], date: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> WidgetRoutineRecord {
        let key = Self.normalizedKey(title)
        let today = Self.dayKey(for: date, calendar: calendar)
        let existing = load().routines[key]
        guard existing?.dayKey == today else { return WidgetRoutineRecord(dayKey: today, completedKeys: []) }
        let valid = Set(items.map(Self.normalizedKey))
        return WidgetRoutineRecord(dayKey: today, completedKeys: existing?.completedKeys.intersection(valid) ?? [])
    }

    func toggleRoutineItem(_ item: String, title: String, items: [String], date: Date = .now, calendar: Calendar = .autoupdatingCurrent) throws {
        _ = try storage.update({ state in
            let key = Self.normalizedKey(title)
            let today = Self.dayKey(for: date, calendar: calendar)
            var record = state.routines[key]?.dayKey == today ? state.routines[key]! : WidgetRoutineRecord(dayKey: today, completedKeys: [])
            let itemKey = Self.normalizedKey(item)
            if record.completedKeys.contains(itemKey) { record.completedKeys.remove(itemKey) } else { record.completedKeys.insert(itemKey) }
            state.routines[key] = record
        }, fallback: WidgetUtilityState(), version: { $0.version })
    }

    func resetRoutine(title: String, date: Date = .now, calendar: Calendar = .autoupdatingCurrent) throws {
        _ = try storage.update({ $0.routines[Self.normalizedKey(title)] = WidgetRoutineRecord(dayKey: Self.dayKey(for: date, calendar: calendar), completedKeys: []) }, fallback: WidgetUtilityState(), version: { $0.version })
    }

    static func dayKey(for date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func nextMidnight(after date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
        calendar.nextDate(after: date, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime) ?? date.addingTimeInterval(86_400)
    }

    private func load() -> WidgetUtilityState {
        (try? storage.read(version: { $0.version })) ?? WidgetUtilityState()
    }

    private func save(_ state: WidgetUtilityState) throws {
        do { try storage.save(state, version: { $0.version }) }
        catch SharedStateStorageError.unavailable { throw WidgetUtilityStateStoreError.appGroupUnavailable }
    }

    private var storage: SharedStateStorage<WidgetUtilityState> {
        if let directoryURL { return SharedStateStorage(key: Self.storageKey, currentVersion: WidgetUtilityState.schemaVersion, directoryURL: directoryURL, legacyDefaults: defaults) }
        return SharedStateStorage(key: Self.storageKey, currentVersion: WidgetUtilityState.schemaVersion, defaults: defaults)
    }
}

enum CounterOperation { case increment, decrement, reset }

enum WidgetDestinationURL {
    private static let rejectedSchemes: Set<String> = ["file", "data", "javascript"]

    static func normalized(_ value: String) -> URL? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              !rejectedSchemes.contains(scheme),
              scheme.range(of: "^[a-z][a-z0-9+.-]*$", options: .regularExpression) != nil
        else { return nil }
        return url
    }
}
