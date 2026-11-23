import Foundation

struct WidgetInteractionState: Codable, Equatable {
    static let schemaVersion = 1

    var version = schemaVersion
    var taskCompletionByDay: [String: Set<String>] = [:]
    var habitCompletionDays: [String: Set<String>] = [:]
}

enum WidgetInteractionStateStoreError: Error {
    case appGroupUnavailable
}

struct WidgetInteractionStateStore {
    private static let storageKey = "widget-interaction-state-v1"
    private let defaults: UserDefaults?

    init(defaults: UserDefaults? = UserDefaults(suiteName: AppGroupIdentifiers.primary)) {
        self.defaults = defaults
    }

    func isTaskComplete(
        _ task: String,
        on date: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Bool {
        load().taskCompletionByDay[Self.dayKey(for: date, calendar: calendar)]?
            .contains(Self.itemKey(task)) == true
    }

    func toggleTask(
        _ task: String,
        on date: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) throws {
        var state = load()
        let dayKey = Self.dayKey(for: date, calendar: calendar)
        let taskKey = Self.itemKey(task)
        var completedTasks = state.taskCompletionByDay[dayKey, default: []]
        if completedTasks.contains(taskKey) {
            completedTasks.remove(taskKey)
        } else {
            completedTasks.insert(taskKey)
        }
        state.taskCompletionByDay = [dayKey: completedTasks]
        try save(state)
    }

    func isHabitComplete(
        _ habit: String,
        on date: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Bool {
        load().habitCompletionDays[Self.itemKey(habit)]?
            .contains(Self.dayKey(for: date, calendar: calendar)) == true
    }

    func toggleHabit(
        _ habit: String,
        on date: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) throws {
        var state = load()
        let habitKey = Self.itemKey(habit)
        let dayKey = Self.dayKey(for: date, calendar: calendar)
        var completedDays = state.habitCompletionDays[habitKey, default: []]
        if completedDays.contains(dayKey) {
            completedDays.remove(dayKey)
        } else {
            completedDays.insert(dayKey)
        }
        state.habitCompletionDays[habitKey] = completedDays
        try save(state)
    }

    func habitStreak(
        _ habit: String,
        through date: Date = .now,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Int {
        let completedDays = load().habitCompletionDays[Self.itemKey(habit), default: []]
        var cursor = calendar.startOfDay(for: date)
        if !completedDays.contains(Self.dayKey(for: cursor, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
        }

        var streak = 0
        while completedDays.contains(Self.dayKey(for: cursor, calendar: calendar)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    static func nextMidnight(
        after date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(86_400)
    }

    private func load() -> WidgetInteractionState {
        guard let data = defaults?.data(forKey: Self.storageKey),
              let state = try? JSONDecoder().decode(WidgetInteractionState.self, from: data),
              state.version == WidgetInteractionState.schemaVersion else {
            return WidgetInteractionState()
        }
        return state
    }

    private func save(_ state: WidgetInteractionState) throws {
        guard let defaults else {
            throw WidgetInteractionStateStoreError.appGroupUnavailable
        }
        let data = try JSONEncoder().encode(state)
        defaults.set(data, forKey: Self.storageKey)
    }

    private static func itemKey(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func dayKey(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }
}
