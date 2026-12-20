import Foundation
import Darwin

enum PomodoroPhase: String, Codable, Equatable {
    case work
    case breakTime
    case longBreak

    var title: String {
        switch self {
        case .work: "Focus"
        case .breakTime: "Break"
        case .longBreak: "Long Break"
        }
    }
}

enum PomodoroStatus: String, Codable, Equatable {
    case idle
    case running
    case paused
}

struct PomodoroWidgetState: Codable, Equatable {
    static let schemaVersion = 3
    static let defaultFocusDurationSeconds = 25 * 60
    static let defaultBreakDurationSeconds = 5 * 60
    static let defaultLongBreakDurationSeconds = 15 * 60
    static let defaultFocusSessionsBeforeLongBreak = 4

    var version = schemaVersion
    var phase: PomodoroPhase = .work
    var status: PomodoroStatus = .idle
    var remainingSeconds = defaultFocusDurationSeconds
    var endDate: Date?
    var focusDurationSeconds = defaultFocusDurationSeconds
    var breakDurationSeconds = defaultBreakDurationSeconds
    var autoStartNextInterval = false
    var longBreakDurationSeconds = defaultLongBreakDurationSeconds
    var focusSessionsBeforeLongBreak = defaultFocusSessionsBeforeLongBreak
    var completedFocusSessions = 0

    static let fallback = PomodoroWidgetState()

    init(
        version: Int = schemaVersion,
        phase: PomodoroPhase = .work,
        status: PomodoroStatus = .idle,
        remainingSeconds: Int = defaultFocusDurationSeconds,
        endDate: Date? = nil,
        focusDurationSeconds: Int = defaultFocusDurationSeconds,
        breakDurationSeconds: Int = defaultBreakDurationSeconds,
        autoStartNextInterval: Bool = false,
        longBreakDurationSeconds: Int = defaultLongBreakDurationSeconds,
        focusSessionsBeforeLongBreak: Int = defaultFocusSessionsBeforeLongBreak,
        completedFocusSessions: Int = 0
    ) {
        self.version = version
        self.phase = phase
        self.status = status
        self.remainingSeconds = remainingSeconds
        self.endDate = endDate
        self.focusDurationSeconds = Self.clampedFocusDuration(focusDurationSeconds)
        self.breakDurationSeconds = Self.clampedBreakDuration(breakDurationSeconds)
        self.autoStartNextInterval = autoStartNextInterval
        self.longBreakDurationSeconds = Self.clampedLongBreakDuration(longBreakDurationSeconds)
        self.focusSessionsBeforeLongBreak = Self.clampedFocusSessionsBeforeLongBreak(
            focusSessionsBeforeLongBreak
        )
        self.completedFocusSessions = max(completedFocusSessions, 0)
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case phase
        case status
        case remainingSeconds
        case endDate
        case focusDurationSeconds
        case breakDurationSeconds
        case autoStartNextInterval
        case longBreakDurationSeconds
        case focusSessionsBeforeLongBreak
        case completedFocusSessions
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
        autoStartNextInterval = try container.decodeIfPresent(Bool.self, forKey: .autoStartNextInterval) ?? false
        longBreakDurationSeconds = Self.clampedLongBreakDuration(
            try container.decodeIfPresent(Int.self, forKey: .longBreakDurationSeconds)
                ?? Self.defaultLongBreakDurationSeconds
        )
        focusSessionsBeforeLongBreak = Self.clampedFocusSessionsBeforeLongBreak(
            try container.decodeIfPresent(Int.self, forKey: .focusSessionsBeforeLongBreak)
                ?? Self.defaultFocusSessionsBeforeLongBreak
        )
        completedFocusSessions = max(
            try container.decodeIfPresent(Int.self, forKey: .completedFocusSessions) ?? 0,
            0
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

    mutating func configure(
        focusMinutes: Int,
        breakMinutes: Int,
        autoStartNextInterval: Bool? = nil,
        longBreakMinutes: Int? = nil,
        focusSessionsBeforeLongBreak: Int? = nil
    ) {
        focusDurationSeconds = Self.clampedFocusDuration(focusMinutes * 60)
        breakDurationSeconds = Self.clampedBreakDuration(breakMinutes * 60)
        if let autoStartNextInterval {
            self.autoStartNextInterval = autoStartNextInterval
        }
        if let longBreakMinutes {
            longBreakDurationSeconds = Self.clampedLongBreakDuration(longBreakMinutes * 60)
        }
        if let focusSessionsBeforeLongBreak {
            self.focusSessionsBeforeLongBreak = Self.clampedFocusSessionsBeforeLongBreak(
                focusSessionsBeforeLongBreak
            )
        }
        completedFocusSessions = 0
        version = Self.schemaVersion
        reset()
    }

    mutating func reconcile(at date: Date) {
        var transitions = 0
        while status == .running,
              let intervalEnd = endDate,
              intervalEnd <= date,
              transitions < 10_000 {
            advanceInterval(at: intervalEnd, countsCompletedFocus: true)
            transitions += 1
        }
    }

    mutating func skip(at date: Date) {
        let intervalAlreadyElapsed = status == .running && resolvedRemainingSeconds(at: date) == 0
        reconcile(at: date)
        guard !intervalAlreadyElapsed else { return }
        advanceInterval(at: date, countsCompletedFocus: false)
    }

    func resolvedRemainingSeconds(at date: Date) -> Int {
        guard status == .running, let endDate else { return max(remainingSeconds, 0) }
        // A timeline sample can precede a just-committed start or resume.
        let elapsedBound = min(endDate.timeIntervalSince(date).rounded(.up), Double(remainingSeconds))
        return Int(max(0, elapsedBound))
    }

    func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .work: focusDurationSeconds
        case .breakTime: breakDurationSeconds
        case .longBreak: longBreakDurationSeconds
        }
    }

    var focusMinutes: Int { focusDurationSeconds / 60 }
    var breakMinutes: Int { breakDurationSeconds / 60 }
    var longBreakMinutes: Int { longBreakDurationSeconds / 60 }

    var focusRoundInCycle: Int {
        completedFocusSessions % focusSessionsBeforeLongBreak
    }

    private mutating func advanceInterval(at date: Date, countsCompletedFocus: Bool) {
        switch phase {
        case .work:
            if countsCompletedFocus {
                completedFocusSessions += 1
            }
            phase = countsCompletedFocus
                && completedFocusSessions.isMultiple(of: focusSessionsBeforeLongBreak)
                ? .longBreak
                : .breakTime
        case .breakTime, .longBreak:
            phase = .work
        }

        remainingSeconds = durationSeconds(for: phase)
        if autoStartNextInterval {
            status = .running
            endDate = date.addingTimeInterval(TimeInterval(remainingSeconds))
        } else {
            status = .idle
            endDate = nil
        }
    }

    private static func clampedFocusDuration(_ seconds: Int) -> Int {
        min(max(seconds, 5 * 60), 120 * 60)
    }

    private static func clampedBreakDuration(_ seconds: Int) -> Int {
        min(max(seconds, 1 * 60), 60 * 60)
    }

    private static func clampedLongBreakDuration(_ seconds: Int) -> Int {
        min(max(seconds, 10 * 60), 45 * 60)
    }

    private static func clampedFocusSessionsBeforeLongBreak(_ sessions: Int) -> Int {
        min(max(sessions, 2), 6)
    }
}

enum PomodoroWidgetStateStoreError: Error, Equatable, LocalizedError {
    case appGroupUnavailable
    case corruptData
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .appGroupUnavailable:
            "Shared timer storage is unavailable. Reopen Widehour or update the app."
        case .corruptData:
            "Saved timer data could not be read. You can reset it to start a new session."
        case .unsupportedVersion:
            "This timer was saved by a newer app version. Update Widehour to use it."
        }
    }
}

struct PomodoroWidgetStateStore {
    private static let storageKey = "pomodoro-widget-state-v1"
    private let defaults: UserDefaults?
    private let directoryURL: URL?

    init() {
        let group = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary
        )
        directoryURL = group?.appendingPathComponent("Pomodoro", isDirectory: true)
        defaults = group == nil ? nil : UserDefaults(suiteName: AppGroupIdentifiers.primary)
    }

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        directoryURL = nil
    }

    init(directoryURL: URL, legacyDefaults: UserDefaults? = nil) {
        self.directoryURL = directoryURL
        defaults = legacyDefaults
    }

    private var stateURL: URL? { directoryURL?.appendingPathComponent("state.json") }

    private func readStoredState() -> Result<PomodoroWidgetState, PomodoroWidgetStateStoreError> {
        let data: Data?
        if let stateURL, FileManager.default.fileExists(atPath: stateURL.path) {
            do { data = try Data(contentsOf: stateURL) }
            catch { return .failure(.appGroupUnavailable) }
        } else {
            guard defaults != nil || directoryURL != nil else { return .failure(.appGroupUnavailable) }
            data = defaults?.data(forKey: Self.storageKey)
        }
        guard let data else { return .success(.fallback) }
        guard var state = try? JSONDecoder().decode(PomodoroWidgetState.self, from: data),
              state.version > 0 else {
            // A newer schema can introduce unknown phases or change field types.
            if let header = try? JSONDecoder().decode(SharedStateVersion.self, from: data),
               header.version > PomodoroWidgetState.schemaVersion {
                return .failure(.unsupportedVersion(header.version))
            }
            return .failure(.corruptData)
        }
        guard state.version <= PomodoroWidgetState.schemaVersion else {
            return .failure(.unsupportedVersion(state.version))
        }
        state.version = PomodoroWidgetState.schemaVersion
        return .success(state)
    }

    func diagnosticLoad(at date: Date = .now) -> Result<PomodoroWidgetState, PomodoroWidgetStateStoreError> {
        readStoredState().map { stored in
            var state = stored
            state.reconcile(at: date)
            return state
        }
    }

    func load(at date: Date = .now) -> PomodoroWidgetState {
        (try? diagnosticLoad(at: date).get()) ?? .fallback
    }

    func loadForMutation() throws -> PomodoroWidgetState {
        try readStoredState().get()
    }

    @discardableResult
    func update(_ change: (inout PomodoroWidgetState) -> Void) throws -> PomodoroWidgetState {
        try withWriteLock {
            let original = try loadForMutation()
            var updated = original
            change(&updated)
            if updated != original || stateURL.map({ !FileManager.default.fileExists(atPath: $0.path) }) == true {
                try write(updated)
            }
            return updated
        }
    }

    func recoverCorruptTimer() throws {
        try withWriteLock {
            // Another process may have replaced the file while confirmation was open.
            switch readStoredState() {
            case .failure(.corruptData): try write(.fallback)
            case .failure(let error): throw error
            case .success: break
            }
        }
    }

    func save(_ state: PomodoroWidgetState) throws {
        try withWriteLock { try write(state) }
    }

    private func write(_ state: PomodoroWidgetState) throws {
        let data = try JSONEncoder().encode(state)
        if let stateURL {
            try data.write(to: stateURL, options: .atomic)
        } else if let defaults {
            defaults.set(data, forKey: Self.storageKey)
        } else {
            throw PomodoroWidgetStateStoreError.appGroupUnavailable
        }
    }

    private func withWriteLock<T>(_ operation: () throws -> T) throws -> T {
        guard let directoryURL else {
            guard defaults != nil else { throw PomodoroWidgetStateStoreError.appGroupUnavailable }
            return try operation()
        }
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let lockURL = directoryURL.appendingPathComponent("state.lock")
        let descriptor = lockURL.path.withCString { open($0, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR) }
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { _ = flock(descriptor, LOCK_UN) }
        return try operation()
    }
}
