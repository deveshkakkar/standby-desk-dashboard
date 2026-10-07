import Foundation

enum PomodoroPhase: String, Codable, Equatable {
    case work
    case breakTime

    var title: String {
        switch self {
        case .work: "Focus"
        case .breakTime: "Break"
        }
    }
}

enum PomodoroStatus: String, Codable, Equatable {
    case idle
    case running
    case paused
}

struct PomodoroWidgetState: Codable, Equatable {
    static let schemaVersion = 1

    var version = schemaVersion
    var phase: PomodoroPhase = .work
    var status: PomodoroStatus = .idle
    var remainingSeconds = 25 * 60
    var endDate: Date?

    static let fallback = PomodoroWidgetState()

    mutating func toggle(at date: Date) {
        reconcile(at: date)
        switch status {
        case .idle, .paused:
            status = .running
            endDate = date.addingTimeInterval(TimeInterval(remainingSeconds))
        case .running:
            remainingSeconds = resolvedRemainingSeconds(at: date)
            status = .paused
            endDate = nil
        }
    }

    mutating func reset() {
        phase = .work
        status = .idle
        remainingSeconds = 25 * 60
        endDate = nil
    }

    mutating func reconcile(at date: Date) {
        guard status == .running, resolvedRemainingSeconds(at: date) == 0 else { return }
        phase = phase == .work ? .breakTime : .work
        status = .idle
        remainingSeconds = phase == .work ? 25 * 60 : 5 * 60
        endDate = nil
    }

    func resolvedRemainingSeconds(at date: Date) -> Int {
        guard status == .running, let endDate else { return max(remainingSeconds, 0) }
        return max(Int(endDate.timeIntervalSince(date).rounded(.up)), 0)
    }
}

struct PomodoroWidgetStateStore {
    private static let storageKey = "pomodoro-widget-state-v1"
    private let defaults: UserDefaults?

    init(defaults: UserDefaults? = UserDefaults(suiteName: AppGroupIdentifiers.primary)) {
        self.defaults = defaults
    }

    func load(at date: Date = .now) -> PomodoroWidgetState {
        guard let data = defaults?.data(forKey: Self.storageKey),
              var state = try? JSONDecoder().decode(PomodoroWidgetState.self, from: data),
              state.version == PomodoroWidgetState.schemaVersion else {
            return .fallback
        }
        state.reconcile(at: date)
        return state
    }

    func save(_ state: PomodoroWidgetState) throws {
        let data = try JSONEncoder().encode(state)
        defaults?.set(data, forKey: Self.storageKey)
    }
}
