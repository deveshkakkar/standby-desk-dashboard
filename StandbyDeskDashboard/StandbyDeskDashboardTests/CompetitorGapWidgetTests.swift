import Foundation
import Testing

@testable import StandbyDeskDashboard

struct CompetitorGapWidgetTests {
  private var utcCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }

  @Test func storesExposeMissingUnavailableInvalidAndSchemaMismatch() throws {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let defaults = UserDefaults(suiteName: "test.results.\(UUID().uuidString)")!
    #expect(
      {
        if case .missing = WaterGoalStore(defaults: defaults, calendar: utcCalendar).loadResult(
          date)
        {
          return true
        }
        return false
      }())
    defaults.set(Data("bad".utf8), forKey: "competitor.water.v1.default")
    #expect(
      {
        if case .invalid = WaterGoalStore(defaults: defaults, calendar: utcCalendar).loadResult(
          date)
        {
          return true
        }
        return false
      }())
    var unsupported = WaterGoalState()
    unsupported.version = 99
    defaults.set(try JSONEncoder().encode(unsupported), forKey: "competitor.water.v1.default")
    #expect(
      {
        if case .unsupportedVersion = WaterGoalStore(defaults: defaults, calendar: utcCalendar)
          .loadResult(date)
        {
          return true
        }
        return false
      }())
    #expect(
      {
        if case .unavailable = WaterGoalStore(defaults: nil, calendar: utcCalendar).loadResult(date)
        {
          return true
        }
        return false
      }())
  }

  @Test func firstMutationInitializesMissingStores() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    let defaults = UserDefaults(suiteName: "test.first-mutation.\(UUID().uuidString)")!
    let water = WaterGoalStore(defaults: defaults, profile: "water", calendar: calendar)
    var waterState = try water.stateForMutation(
      default: WaterGoalState(
        dayKey: FeatureCalendar.dayKey(date, calendar: calendar), goal: 80, increment: 10), at: date
    )
    waterState.add(date)
    try water.save(waterState)
    #expect(water.loadResult(date).value?.total == 10)
    let medication = MedicationCheckStore(defaults: defaults, profile: "med", calendar: calendar)
    var medicationState = try medication.stateForMutation(
      default: MedicationCheckState(
        dayKey: FeatureCalendar.dayKey(date, calendar: calendar), label: "Vitamin"), at: date)
    medicationState.taken = true
    try medication.save(medicationState)
    #expect(medication.loadResult(date).value?.taken == true)
    let expense = QuickExpenseStore(defaults: defaults, profile: "expense", calendar: calendar)
    var expenseState = try expense.stateForMutation(
      default: QuickExpenseState(
        monthKey: FeatureCalendar.monthKey(date, calendar: calendar), budget: 100,
        currencyCode: "USD", presets: [5, 10, 20]), at: date)
    expenseState.expenses.append(ExpenseRecord(amount: 5, date: date))
    try expense.save(expenseState)
    #expect(expense.loadResult(date).value?.spent == 5)
  }

  @Test func expenseRejectsNegativeRecordsAndProfilesNormalize() throws {
    let defaults = UserDefaults(suiteName: "test.invalid-expense.\(UUID().uuidString)")!
    let store = QuickExpenseStore(defaults: defaults, profile: " Team A ", calendar: utcCalendar)
    var state = QuickExpenseState(
      monthKey: FeatureCalendar.monthKey(
        Date(timeIntervalSince1970: 1_700_000_000), calendar: utcCalendar))
    state.expenses = [ExpenseRecord(amount: -1, date: Date(timeIntervalSince1970: 1_700_000_000))]
    #expect(throws: CompetitorGapStoreError.invalid) { try store.save(state) }
    #expect(store.profile == "team-a")
  }

  @Test func agendaKeepsOngoingAllDayAndTruncatesDeterministically() {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let events = [
      AgendaEvent(
        title: "past", startDate: now.addingTimeInterval(-100), endDate: now.addingTimeInterval(-1),
        isAllDay: false),
      AgendaEvent(
        title: "ongoing all day", startDate: now.addingTimeInterval(-100),
        endDate: now.addingTimeInterval(100), isAllDay: true),
      AgendaEvent(
        title: "cancelled", startDate: now.addingTimeInterval(1), isAllDay: false, isCancelled: true
      ), AgendaEvent(title: "a", startDate: now.addingTimeInterval(2), isAllDay: false),
      AgendaEvent(title: "b", startDate: now.addingTimeInterval(3), isAllDay: false),
      AgendaEvent(title: "c", startDate: now.addingTimeInterval(4), isAllDay: false),
    ]
    #expect(AgendaHelper.upcoming(events, now: now).map(\.title) == ["ongoing all day", "a", "b"])
    #expect(
      AgendaHelper.upcoming(events, now: now, includeAllDay: false).map(\.title) == ["a", "b", "c"])
  }

  @Test func agendaRefreshUsesBoundariesAndNeverPast() {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let ongoing = AgendaEvent(
      title: "ongoing", startDate: now.addingTimeInterval(-60),
      endDate: now.addingTimeInterval(120), isAllDay: true)
    let future = AgendaEvent(
      title: "future", startDate: now.addingTimeInterval(300), endDate: now.addingTimeInterval(600),
      isAllDay: false)
    #expect(AgendaHelper.nextRefresh([ongoing, future], now: now) == ongoing.endDate)
    #expect(AgendaHelper.nextRefresh([], now: now) > now)
  }

  @Test func waterUnitConversionPreservesUndoHistory() {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    var state = WaterGoalState(dayKey: "2023-11-14", goal: 64, increment: 8, unit: "oz")
    state.add(date)
    state.converted(to: "ml")
    #expect(abs(state.total - 236.588) < 0.01)
    state.undo(date)
    #expect(state.total == 0)
  }

  @Test func milliliterWaterSequenceKeepsUnitAndNeverRevertsToOunces() {
    let date = Date(timeIntervalSince1970: 1_700_000_000)
    var state = WaterGoalState(dayKey: "2023-11-14", goal: 500, increment: 250, unit: "ml")
    state.add(date)
    #expect(state.unit == "ml")
    #expect(state.total == 250)
    state.undo(date)
    #expect(state.unit == "ml")
    #expect(state.total == 0)
    state.add(date)
    state.reset(date)
    #expect(state.unit == "ml")
    #expect(state.total == 0)
  }

  @Test func calendarDiagnosticsRouteResolvesOnlyExpectedURL() {
    #expect(
      StandbyDeskURLRoute.resolve(URL(string: "standbydesk://diagnostics/calendar")!)
        == .calendarDiagnostics)
    #expect(
      StandbyDeskURLRoute.resolve(URL(string: "standbydesk://diagnostics/other")!) == .unknown)
  }
  @Test func waterProfilesAreIsolatedAndClampUndo() throws {
    let defaults = UserDefaults(suiteName: "test.water.\(UUID().uuidString)")!
    var a = WaterGoalStore(defaults: defaults, profile: "a").load()
    a.increment = 8
    a.add()
    try WaterGoalStore(defaults: defaults, profile: "a").save(a)
    #expect(WaterGoalStore(defaults: defaults, profile: "a").load().total == 8)
    #expect(WaterGoalStore(defaults: defaults, profile: "b").load().total == 0)
    a.undo()
    #expect(a.total == 0)
  }

  @Test func medicationIsIdempotentAndResetsAtNewDay() throws {
    let defaults = UserDefaults(suiteName: "test.med.\(UUID().uuidString)")!
    let calendar = utcCalendar
    let date = calendar.date(from: DateComponents(year: 2023, month: 11, day: 14, hour: 12))!
    let store = MedicationCheckStore(defaults: defaults, profile: "one", calendar: calendar)
    var state = store.load(date)
    state.label = "Vitamin"
    state.taken = true
    try store.save(state)
    var loaded = store.load(date)
    loaded.taken = true
    try store.save(loaded)
    #expect(store.load(date).taken)
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: date)!
    #expect(!store.load(tomorrow).taken)
  }

  @Test func expenseProfilesAndMonthReset() throws {
    let defaults = UserDefaults(suiteName: "test.expense.\(UUID().uuidString)")!
    let calendar = utcCalendar
    let date = calendar.date(from: DateComponents(year: 2023, month: 11, day: 14, hour: 12))!
    let store = QuickExpenseStore(defaults: defaults, profile: "ledger", calendar: calendar)
    var state = store.load(date)
    state.expenses = [ExpenseRecord(amount: 20, date: date)]
    try store.save(state)
    #expect(store.load(date).spent == 20)
    #expect(
      QuickExpenseStore(defaults: defaults, profile: "other", calendar: calendar).load(date).spent
        == 0)
    let nextMonth = calendar.date(from: DateComponents(year: 2023, month: 12, day: 1, hour: 12))!
    #expect(store.load(nextMonth).spent == 0)
  }

  @Test func agendaAndClockHelpersAreDeterministic() {
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    let events = [
      AgendaEvent(title: "past", startDate: now.addingTimeInterval(-1), isAllDay: false),
      AgendaEvent(title: "future", startDate: now.addingTimeInterval(1), isAllDay: false),
    ]
    #expect(AgendaHelper.upcoming(events, now: now).map(\.title) == ["future"])
    let zone = TimeZone(secondsFromGMT: 0)!
    let calendar = utcCalendar
    let day = calendar.date(from: DateComponents(year: 2023, month: 11, day: 14, hour: 7))!
    let evening = calendar.date(
      from: DateComponents(year: 2023, month: 11, day: 14, hour: 18, minute: 59))!
    let night = calendar.date(from: DateComponents(year: 2023, month: 11, day: 14, hour: 19))!
    #expect(DualWorldClockHelper.isDay(day, zone: zone))
    #expect(DualWorldClockHelper.isDay(evening, zone: zone))
    #expect(!DualWorldClockHelper.isDay(night, zone: zone))
  }

  @Test func registryHasSeventeenUniqueKinds() {
    #expect(DeskWidgetKind.allCases.count == 17)
    #expect(Set(DeskWidgetKind.allCases.map(\.widgetKindIdentifier)).count == 17)
    #expect(DeskWidgetKind.matching(query: "water", filter: .all).contains(.waterGoal))
    #expect(DeskWidgetKind.matching(query: "weather", filter: .all) == [.weather])
  }
}
