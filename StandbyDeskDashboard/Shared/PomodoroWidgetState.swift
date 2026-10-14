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
    static let schemaVersion = 2
    static let defaultFocusDurationSeconds = 25 * 60
    static let defaultBreakDurationSeconds = 5 * 60

    var version = schemaVersion
    var phase: PomodoroPhase = .work
    var status: PomodoroStatus = .idle
    var remainingSeconds = defaultFocusDurationSeconds
    var endDate: Date?
    var focusDurationSeconds = defaultFocusDurationSeconds
    var breakDurationSeconds = defaultBreakDurationSeconds

    static let fallback = PomodoroWidgetState()

    init(
        version: Int = schemaVersion,
        phase: PomodoroPhase = .work,
        status: PomodoroStatus = .idle,
        remainingSeconds: Int = defaultFocusDurationSeconds,
        endDate: Date? = nil,
        focusDurationSeconds: Int = defaultFocusDurationSeconds,
        breakDurationSeconds: Int = defaultBreakDurationSeconds
    ) {
        self.version = version
        self.phase = phase
        self.status = status
        self.remainingSeconds = remainingSeconds
        self.endDate = endDate
        self.focusDurationSeconds = Self.clampedFocusDuration(focusDurationSeconds)
        self.breakDurationSeconds = Self.clampedBreakDuration(breakDurationSeconds)
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case phase
        case status
        case remainingSeconds
        case endDate
        case focusDurationSeconds
        case breakDurationSeconds
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        phase = try container.decodeIfPresent(PomodoroPhase.self, forKey: .phase) ?? .work
        status = try container.decodeIfPresent(PomodoroStatus.self, forKey: .status) ?? .idle
        remainingSeconds = try container.decodeIfPresent(Int.self, forKey: .remainingSeconds)
            ?? Self.defaultFocusDurationSeconds
        endDate = try container.decodeIfPresent(Date.self, forKey: .endDate)
        focusDurationSeconds = Self.clampedFocusDuration(
            try container.decodeIfPresent(Int.self, forKey: .focusDurationSeconds)
                ?? Self.defaultFocusDurationSeconds
        )
        breakDurationSeconds = Self.clampedBreakDuration(
            try container.decodeIfPresent(Int.self, forKey: .breakDurationSeconds)
                ?? Self.defaultBreakDurationSeconds
        )
    }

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
        remainingSeconds = focusDurationSeconds
        endDate = nil
    }

    mutating func configure(focusMinutes: Int, breakMinutes: Int) {
        focusDurationSeconds = Self.clampedFocusDuration(focusMinutes * 60)
        breakDurationSeconds = Self.clampedBreakDuration(breakMinutes * 60)
        version = Self.schemaVersion
        reset()
    }

    mutating func reconcile(at date: Date) {
        guard status == .running, resolvedRemainingSeconds(at: date) == 0 else { return }
        phase = phase == .work ? .breakTime : .work
        status = .idle
        remainingSeconds = durationSeconds(for: phase)
        endDate = nil
    }

    func resolvedRemainingSeconds(at date: Date) -> Int {
        guard status == .running, let endDate else { return max(remainingSeconds, 0) }
        return max(Int(endDate.timeIntervalSince(date).rounded(.up)), 0)
    }

    func durationSeconds(for phase: PomodoroPhase) -> Int {
        phase == .work ? focusDurationSeconds : breakDurationSeconds
    }

    var focusMinutes: Int { focusDurationSeconds / 60 }
    var breakMinutes: Int { breakDurationSeconds / 60 }

    private static func clampedFocusDuration(_ seconds: Int) -> Int {
        min(max(seconds, 5 * 60), 120 * 60)
    }

    private static func clampedBreakDuration(_ seconds: Int) -> Int {
        min(max(seconds, 1 * 60), 60 * 60)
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
              state.version <= PomodoroWidgetState.schemaVersion else {
            return .fallback
        }
        state.version = PomodoroWidgetState.schemaVersion
        state.reconcile(at: date)
        return state
    }

    func save(_ state: PomodoroWidgetState) throws {
        let data = try JSONEncoder().encode(state)
        defaults?.set(data, forKey: Self.storageKey)
    }
}
