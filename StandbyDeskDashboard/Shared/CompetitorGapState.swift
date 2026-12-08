import Foundation

enum FeatureCalendar {
  static func dayKey(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }
  static func monthKey(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let c = calendar.dateComponents([.year, .month], from: date)
    return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
  }
  static func nextDay(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    calendar.nextDate(
      after: date, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
      ?? date.addingTimeInterval(86400)
  }
  static func nextMonth(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    calendar.date(
      byAdding: .month, value: 1,
      to: calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date)
      ?? date.addingTimeInterval(2_592_000)
  }
}

enum CompetitorGapLoad<Value> {
  case value(Value)
  case missing
  case unavailable
  case invalid
  case unsupportedVersion
}
extension CompetitorGapLoad {
  var value: Value? {
    if case .value(let value) = self { return value }
    return nil
  }

  func stateForMutation(
    default initial: Value,
    isValid: (Value) -> Bool,
    reconcile: (inout Value) -> Void
  ) throws -> Value {
    switch self {
    case .value(let state):
      return state
    case .missing:
      guard isValid(initial) else { throw CompetitorGapStoreError.invalid }
      var state = initial
      reconcile(&state)
      return state
    case .unavailable:
      throw CompetitorGapStoreError.unavailable
    case .invalid:
      throw CompetitorGapStoreError.invalid
    case .unsupportedVersion:
      throw CompetitorGapStoreError.unsupportedVersion
    }
  }
}

enum CompetitorGapStoreError: Error, Equatable { case unavailable, invalid, unsupportedVersion }
enum CompetitorGapAvailability: Equatable { case live, setup, unavailable, invalid }

private func normalizedCompetitorProfile(_ profile: String) -> String {
  let value = profile.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
  let safe = value.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? $0 : "-" }
  let result = String(safe).trimmingCharacters(in: CharacterSet(charactersIn: "-_"))
  return result.isEmpty ? "default" : result
}

struct WaterGoalState: Codable, Equatable {
  var version = 1
  var dayKey = ""
  var goal = 64.0
  var increment = 8.0
  var total = 0.0
  var history: [Double] = []
  var unit = "oz"

  private enum CodingKeys: String, CodingKey {
    case version, dayKey, goal, increment, total, history, unit
  }
  init(
    dayKey: String = "", goal: Double = 64, increment: Double = 8, total: Double = 0,
    history: [Double] = [], unit: String = "oz"
  ) {
    self.dayKey = dayKey
    self.goal = goal
    self.increment = increment
    self.total = total
    self.history = history
    self.unit = unit
  }
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    version = try c.decode(Int.self, forKey: .version)
    dayKey = try c.decode(String.self, forKey: .dayKey)
    goal = try c.decode(Double.self, forKey: .goal)
    increment = try c.decode(Double.self, forKey: .increment)
    total = try c.decode(Double.self, forKey: .total)
    history = try c.decode([Double].self, forKey: .history)
    unit = try c.decodeIfPresent(String.self, forKey: .unit) ?? "oz"
  }
  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(version, forKey: .version)
    try c.encode(dayKey, forKey: .dayKey)
    try c.encode(goal, forKey: .goal)
    try c.encode(increment, forKey: .increment)
    try c.encode(total, forKey: .total)
    try c.encode(history, forKey: .history)
    try c.encode(unit, forKey: .unit)
  }
  mutating func reconcile(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    let key = FeatureCalendar.dayKey(date, calendar: calendar)
    if dayKey != key {
      dayKey = key
      total = 0
      history = []
    }
  }
  mutating func add(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    reconcile(date, calendar: calendar)
    total += increment
    history.append(increment)
  }
  mutating func undo(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    reconcile(date, calendar: calendar)
    guard let x = history.popLast() else { return }
    total = max(0, total - x)
  }
  mutating func reset(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    dayKey = FeatureCalendar.dayKey(date, calendar: calendar)
    total = 0
    history = []
  }
  mutating func converted(to targetUnit: String) {
    guard unit != targetUnit else { return }
    let factor = targetUnit == "ml" ? 29.5735 : 1 / 29.5735
    goal *= factor
    increment *= factor
    total *= factor
    history = history.map { $0 * factor }
    unit = targetUnit
  }
  var isValid: Bool {
    let shape = dayKey.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    let finite = [goal, increment, total].allSatisfy { $0.isFinite }
    let sum = history.reduce(0, +)
    return version == 1 && shape && ["oz", "ml"].contains(unit) && finite && goal > 0
      && increment > 0 && total >= 0 && history.allSatisfy { $0.isFinite && $0 > 0 }
      && abs(total - sum) <= max(0.01, abs(total) * 0.0001)
  }
  static let fallback = WaterGoalState(dayKey: FeatureCalendar.dayKey(.now))
}
struct WaterGoalStore {
  let defaults: UserDefaults?
  let profile: String
  let calendar: Calendar
  private let directoryURL: URL?
  init(profile: String = "default", calendar: Calendar = .autoupdatingCurrent) {
    let group = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary)
    self.defaults = group.flatMap { _ in UserDefaults(suiteName: AppGroupIdentifiers.primary) }
    directoryURL = group?.appendingPathComponent("Competitor", isDirectory: true)
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  init(
    defaults: UserDefaults?, profile: String = "default",
    calendar: Calendar = .autoupdatingCurrent
  ) {
    self.defaults = defaults
    directoryURL = nil
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  private var key: String { "competitor.water.v1." + profile }
  private var storage: SharedStateStorage<WaterGoalState> {
    if let directoryURL {
      return SharedStateStorage(
        key: key, currentVersion: 1, directoryURL: directoryURL, legacyDefaults: defaults)
    }
    return SharedStateStorage(key: key, currentVersion: 1, defaults: defaults)
  }
  func loadResult(_ date: Date = .now) -> CompetitorGapLoad<WaterGoalState> {
    guard defaults != nil else { return .unavailable }
    let state: WaterGoalState
    do {
      guard let value = try storage.read(version: { $0.version }) else { return .missing }
      state = value
    }
    catch SharedStateStorageError.unsupportedVersion { return .unsupportedVersion }
    catch { return .invalid }
    guard state.version == 1 else { return .unsupportedVersion }
    guard state.isValid else { return .invalid }
    var result = state
    result.reconcile(date, calendar: calendar)
    return .value(result)
  }
  func load(_ date: Date = .now) -> WaterGoalState {
    guard var s = try? storage.read(version: { $0.version }), s.isValid else { return .fallback }
    s.reconcile(date, calendar: calendar)
    return s
  }
  func save(_ s: WaterGoalState) throws {
    guard defaults != nil else { throw CompetitorGapStoreError.unavailable }
    guard s.version == 1, s.isValid else { throw CompetitorGapStoreError.invalid }
    try storage.save(s, version: { $0.version })
  }
  @discardableResult
  func update(
    default initial: WaterGoalState, at date: Date = .now,
    _ change: (inout WaterGoalState) throws -> Void
  ) throws -> WaterGoalState {
    try storage.update({ state in
      guard state.isValid else { throw CompetitorGapStoreError.invalid }
      state.reconcile(date, calendar: calendar)
      try change(&state)
      guard state.version == 1, state.isValid else { throw CompetitorGapStoreError.invalid }
    }, fallback: initial, version: { $0.version })
  }
  func stateForMutation(default initial: WaterGoalState, at date: Date = .now) throws
    -> WaterGoalState
  {
    try loadResult(date).stateForMutation(
      default: initial,
      isValid: { $0.isValid },
      reconcile: { $0.reconcile(date, calendar: calendar) }
    )
  }
}
struct MedicationCheckState: Codable, Equatable {
  var version = 1
  var dayKey = ""
  var label = "Medication"
  var taken = false
  mutating func reconcile(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    let k = FeatureCalendar.dayKey(date, calendar: calendar)
    if dayKey != k {
      dayKey = k
      taken = false
    }
  }
}
extension MedicationCheckState {
  var isValid: Bool {
    version == 1 && !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
}
struct MedicationCheckStore {
  let defaults: UserDefaults?
  let profile: String
  let calendar: Calendar
  private let directoryURL: URL?
  init(profile: String = "default", calendar: Calendar = .autoupdatingCurrent) {
    let group = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary)
    self.defaults = group.flatMap { _ in UserDefaults(suiteName: AppGroupIdentifiers.primary) }
    directoryURL = group?.appendingPathComponent("Competitor", isDirectory: true)
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  init(
    defaults: UserDefaults?, profile: String = "default",
    calendar: Calendar = .autoupdatingCurrent
  ) {
    self.defaults = defaults
    directoryURL = nil
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  private var key: String { "competitor.medication.v1." + profile }
  private var storage: SharedStateStorage<MedicationCheckState> {
    if let directoryURL {
      return SharedStateStorage(
        key: key, currentVersion: 1, directoryURL: directoryURL, legacyDefaults: defaults)
    }
    return SharedStateStorage(key: key, currentVersion: 1, defaults: defaults)
  }
  func loadResult(_ date: Date = .now) -> CompetitorGapLoad<MedicationCheckState> {
    guard defaults != nil else { return .unavailable }
    let loaded: MedicationCheckState?
    do { loaded = try storage.read(version: { $0.version }) }
    catch SharedStateStorageError.unsupportedVersion { return .unsupportedVersion }
    catch { return .invalid }
    guard var s = loaded else { return .missing }
    guard s.version == 1 else { return .unsupportedVersion }
    guard s.isValid else { return .invalid }
    s.reconcile(date, calendar: calendar)
    return .value(s)
  }
  func load(_ date: Date = .now) -> MedicationCheckState {
    guard var s = try? storage.read(version: { $0.version }) else { return MedicationCheckState(dayKey: FeatureCalendar.dayKey(date, calendar: calendar)) }
    s.reconcile(date, calendar: calendar)
    return s
  }
  func save(_ s: MedicationCheckState) throws {
    guard defaults != nil else { throw CompetitorGapStoreError.unavailable }
    guard s.version == 1, s.isValid else { throw CompetitorGapStoreError.invalid }
    try storage.save(s, version: { $0.version })
  }
  @discardableResult
  func update(
    default initial: MedicationCheckState, at date: Date = .now,
    _ change: (inout MedicationCheckState) throws -> Void
  ) throws -> MedicationCheckState {
    try storage.update({ state in
      guard state.isValid else { throw CompetitorGapStoreError.invalid }
      state.reconcile(date, calendar: calendar)
      try change(&state)
      guard state.version == 1, state.isValid else { throw CompetitorGapStoreError.invalid }
    }, fallback: initial, version: { $0.version })
  }
}
extension MedicationCheckStore {
  func stateForMutation(default initial: MedicationCheckState, at date: Date = .now) throws
    -> MedicationCheckState
  {
    try loadResult(date).stateForMutation(
      default: initial,
      isValid: { $0.isValid },
      reconcile: { $0.reconcile(date, calendar: calendar) }
    )
  }
}
struct ExpenseRecord: Codable, Equatable {
  let amount: Decimal
  let date: Date
}
struct QuickExpenseState: Codable, Equatable {
  var version = 1
  var monthKey = ""
  var budget: Decimal = 500
  var currencyCode = "USD"
  var presets: [Decimal] = [5, 10, 20]
  var expenses: [ExpenseRecord] = []
  mutating func reconcile(_ date: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
    let k = FeatureCalendar.monthKey(date, calendar: calendar)
    if monthKey != k {
      monthKey = k
      expenses = []
    }
  }
  var spent: Decimal { expenses.reduce(0) { $0 + $1.amount } }
}
extension QuickExpenseState {
  var isValid: Bool {
    version == 1 && budget >= 0 && !currencyCode.isEmpty && presets.count >= 3
      && presets.allSatisfy { $0 > 0 } && expenses.allSatisfy { $0.amount > 0 }
  }
}
struct QuickExpenseStore {
  let defaults: UserDefaults?
  let profile: String
  let calendar: Calendar
  private let directoryURL: URL?
  init(profile: String = "default", calendar: Calendar = .autoupdatingCurrent) {
    let group = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: AppGroupIdentifiers.primary)
    self.defaults = group.flatMap { _ in UserDefaults(suiteName: AppGroupIdentifiers.primary) }
    directoryURL = group?.appendingPathComponent("Competitor", isDirectory: true)
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  init(
    defaults: UserDefaults?, profile: String = "default",
    calendar: Calendar = .autoupdatingCurrent
  ) {
    self.defaults = defaults
    directoryURL = nil
    self.profile = normalizedCompetitorProfile(profile)
    self.calendar = calendar
  }
  private var key: String { "competitor.expense.v1." + profile }
  private var storage: SharedStateStorage<QuickExpenseState> {
    if let directoryURL {
      return SharedStateStorage(
        key: key, currentVersion: 1, directoryURL: directoryURL, legacyDefaults: defaults)
    }
    return SharedStateStorage(key: key, currentVersion: 1, defaults: defaults)
  }
  func loadResult(_ date: Date = .now) -> CompetitorGapLoad<QuickExpenseState> {
    guard defaults != nil else { return .unavailable }
    let loaded: QuickExpenseState?
    do { loaded = try storage.read(version: { $0.version }) }
    catch SharedStateStorageError.unsupportedVersion { return .unsupportedVersion }
    catch { return .invalid }
    guard var s = loaded else { return .missing }
    guard s.version == 1 else { return .unsupportedVersion }
    guard s.isValid else { return .invalid }
    s.reconcile(date, calendar: calendar)
    return .value(s)
  }
  func load(_ date: Date = .now) -> QuickExpenseState {
    guard var s = try? storage.read(version: { $0.version }) else { return QuickExpenseState(monthKey: FeatureCalendar.monthKey(date, calendar: calendar)) }
    s.reconcile(date, calendar: calendar)
    return s
  }
  func save(_ s: QuickExpenseState) throws {
    guard defaults != nil else { throw CompetitorGapStoreError.unavailable }
    guard s.version == 1, s.isValid else { throw CompetitorGapStoreError.invalid }
    try storage.save(s, version: { $0.version })
  }
  @discardableResult
  func update(
    default initial: QuickExpenseState, at date: Date = .now,
    _ change: (inout QuickExpenseState) throws -> Void
  ) throws -> QuickExpenseState {
    try storage.update({ state in
      guard state.isValid else { throw CompetitorGapStoreError.invalid }
      state.reconcile(date, calendar: calendar)
      try change(&state)
      guard state.version == 1, state.isValid else { throw CompetitorGapStoreError.invalid }
    }, fallback: initial, version: { $0.version })
  }
}
extension QuickExpenseStore {
  func stateForMutation(default initial: QuickExpenseState, at date: Date = .now) throws
    -> QuickExpenseState
  {
    try loadResult(date).stateForMutation(
      default: initial,
      isValid: { $0.isValid },
      reconcile: { $0.reconcile(date) }
    )
  }
}
struct DualWorldClockSettings: Codable, Equatable {
  var firstLabel = "San Francisco"
  var firstZone = "America/Los_Angeles"
  var secondLabel = "London"
  var secondZone = "Europe/London"
  var firstTimeZone: TimeZone? { TimeZone(identifier: firstZone) }
  var secondTimeZone: TimeZone? { TimeZone(identifier: secondZone) }
  var isValid: Bool { firstTimeZone != nil && secondTimeZone != nil }
}
enum DualWorldClockHelper {
  static func isDay(_ date: Date, zone: TimeZone) -> Bool {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = zone
    let h = c.component(.hour, from: date)
    return (7...18).contains(h)
  }
  static func nextMinute(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Date {
    calendar.dateInterval(of: .minute, for: date)?.end ?? date.addingTimeInterval(60)
  }
}
struct AgendaEvent: Equatable {
  let title: String
  let startDate: Date
  let endDate: Date?
  let isAllDay: Bool
  let isCancelled: Bool
  init(
    title: String, startDate: Date, endDate: Date? = nil, isAllDay: Bool, isCancelled: Bool = false
  ) {
    self.title = title
    self.startDate = startDate
    self.endDate = endDate
    self.isAllDay = isAllDay
    self.isCancelled = isCancelled
  }
}
enum AgendaHelper {
  static func upcoming(
    _ events: [AgendaEvent], now: Date, includeAllDay: Bool = true, limit: Int = 3
  ) -> [AgendaEvent] {
    events.filter {
      !$0.isCancelled && (includeAllDay || !$0.isAllDay) && (($0.endDate ?? $0.startDate) >= now)
    }.sorted { $0.startDate == $1.startDate ? $0.title < $1.title : $0.startDate < $1.startDate }
      .prefix(limit).map { $0 }
  }
  static func nextRefresh(_ events: [AgendaEvent], now: Date) -> Date {
    let candidate =
      events.filter { !$0.isCancelled }.compactMap { event -> Date? in
        let boundary = event.startDate > now ? event.startDate : event.endDate
        return boundary
      }.filter { $0 > now }.min() ?? now.addingTimeInterval(1_800)
    return min(candidate, now.addingTimeInterval(21_600))
  }
}
