import AppIntents
import SwiftUI
import WidgetKit

enum WaterUnit: String, AppEnum {
  case ounces = "oz"
  case milliliters = "ml"
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Water unit"
  static let caseDisplayRepresentations: [WaterUnit: DisplayRepresentation] = [
    .ounces: "Ounces", .milliliters: "Milliliters",
  ]
}

struct WaterGoalConfiguration: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Water Goal"
  @Parameter(title: "Profile", default: "default") var profile: String
  @Parameter(title: "Goal", default: 64.0) var goal: Double
  @Parameter(title: "Increment", default: 8.0) var increment: Double
  @Parameter(title: "Unit", default: .ounces) var unit: WaterUnit
  init() {
    profile = "default"
    goal = 64
    increment = 8
    unit = .ounces
  }
}

struct LogWater: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Log Water"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Goal") var goal: Double
  @Parameter(title: "Increment") var increment: Double
  @Parameter(title: "Unit", default: .ounces) var unit: WaterUnit
  init() {
    profile = "default"
    goal = 64
    increment = 8
    unit = .ounces
  }
  init(profile: String, goal: Double, increment: Double, unit: WaterUnit = .ounces) {
    self.profile = profile
    self.goal = goal
    self.increment = increment
    self.unit = unit
  }
  func perform() async throws -> some IntentResult {
    guard goal.isFinite, increment.isFinite, goal > 0, increment > 0 else {
      throw CompetitorGapStoreError.invalid
    }
    let store = WaterGoalStore(profile: profile)
    _ = try store.update(default: WaterGoalState(
        dayKey: FeatureCalendar.dayKey(.now), goal: goal, increment: increment, unit: unit.rawValue)
    ) { state in
      state.converted(to: unit.rawValue); state.goal = goal; state.increment = increment; state.add()
    }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.waterGoal)
    return .result()
  }
}
struct UndoWater: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Undo Water"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Goal") var goal: Double
  @Parameter(title: "Increment") var increment: Double
  @Parameter(title: "Unit", default: .ounces) var unit: WaterUnit
  init() {
    profile = "default"
    goal = 64
    increment = 8
    unit = .ounces
  }
  init(profile: String, goal: Double, increment: Double, unit: WaterUnit = .ounces) {
    self.profile = profile
    self.goal = goal
    self.increment = increment
    self.unit = unit
  }
  func perform() async throws -> some IntentResult {
    guard goal.isFinite, increment.isFinite, goal > 0, increment > 0 else {
      throw CompetitorGapStoreError.invalid
    }
    let store = WaterGoalStore(profile: profile)
    _ = try store.update(default: WaterGoalState(
        dayKey: FeatureCalendar.dayKey(.now), goal: goal, increment: increment, unit: unit.rawValue)
    ) { state in state.converted(to: unit.rawValue); state.undo() }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.waterGoal)
    return .result()
  }
}
struct ResetWater: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Reset Water"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Goal") var goal: Double
  @Parameter(title: "Increment") var increment: Double
  @Parameter(title: "Unit", default: .ounces) var unit: WaterUnit
  init() {
    profile = "default"
    goal = 64
    increment = 8
    unit = .ounces
  }
  init(profile: String, goal: Double, increment: Double, unit: WaterUnit = .ounces) {
    self.profile = profile
    self.goal = goal
    self.increment = increment
    self.unit = unit
  }
  func perform() async throws -> some IntentResult {
    guard goal.isFinite, increment.isFinite, goal > 0, increment > 0 else {
      throw CompetitorGapStoreError.invalid
    }
    let store = WaterGoalStore(profile: profile)
    _ = try store.update(default: WaterGoalState(
        dayKey: FeatureCalendar.dayKey(.now), goal: goal, increment: increment, unit: unit.rawValue)
    ) { state in state.converted(to: unit.rawValue); state.reset() }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.waterGoal)
    return .result()
  }
}
struct WaterGoalEntry: TimelineEntry {
  let date: Date
  let state: WaterGoalState
  let configuration: WaterGoalConfiguration
  let availability: CompetitorGapAvailability
}
struct WaterGoalProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> WaterGoalEntry {
    WaterGoalEntry(
      date: .now, state: .fallback, configuration: WaterGoalConfiguration(), availability: .setup)
  }
  func snapshot(for configuration: WaterGoalConfiguration, in context: Context) async
    -> WaterGoalEntry
  { make(configuration, date: .now, preview: context.isPreview) }
  func timeline(for configuration: WaterGoalConfiguration, in context: Context) async -> Timeline<
    WaterGoalEntry
  > {
    Timeline(
      entries: [make(configuration, date: .now, preview: false)],
      policy: .after(FeatureCalendar.nextDay(.now)))
  }
  private func make(_ c: WaterGoalConfiguration, date: Date, preview: Bool) -> WaterGoalEntry {
    guard c.goal.isFinite, c.increment.isFinite, c.goal > 0, c.increment > 0,
      !c.profile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      return WaterGoalEntry(date: date, state: .fallback, configuration: c, availability: .invalid)
    }
    if preview {
      return WaterGoalEntry(date: date, state: .fallback, configuration: c, availability: .setup)
    }
    switch WaterGoalStore(profile: c.profile).loadResult(date) {
    case .value(var state):
      state.converted(to: c.unit.rawValue)
      state.goal = c.goal
      state.increment = c.increment
      return WaterGoalEntry(date: date, state: state, configuration: c, availability: .live)
    case .missing:
      return WaterGoalEntry(
        date: date,
        state: WaterGoalState(
          dayKey: FeatureCalendar.dayKey(date), goal: c.goal, increment: c.increment,
          unit: c.unit.rawValue), configuration: c, availability: .live)
    case .unavailable:
      return WaterGoalEntry(
        date: date, state: .fallback, configuration: c, availability: .unavailable)
    case .invalid, .unsupportedVersion:
      return WaterGoalEntry(date: date, state: .fallback, configuration: c, availability: .invalid)
    }
  }
}
struct WaterGoalView: View {
  let entry: WaterGoalEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label("Water Goal", systemImage: "drop.fill").font(.headline)
      Spacer(minLength: 0)
      if entry.availability != .live {
        Text(unavailableMessage).font(.headline)
      } else {
        Text(
          "\(entry.state.total, specifier: "%.0f") / \(entry.state.goal, specifier: "%.0f") \(entry.configuration.unit.rawValue)"
        ).font(.title3.bold())
        ProgressView(value: min(entry.state.total / entry.state.goal, 1)).accessibilityLabel(
          "Water progress")
        HStack {
          Button(
            intent: LogWater(
              profile: entry.configuration.profile, goal: entry.configuration.goal,
              increment: entry.configuration.increment, unit: entry.configuration.unit)
          ) { Image(systemName: "plus") }.accessibilityLabel("Log water")
          Button(
            intent: UndoWater(
              profile: entry.configuration.profile, goal: entry.configuration.goal,
              increment: entry.configuration.increment, unit: entry.configuration.unit)
          ) { Image(systemName: "minus") }.accessibilityLabel("Undo latest water log")
          Button(
            intent: ResetWater(
              profile: entry.configuration.profile, goal: entry.configuration.goal,
              increment: entry.configuration.increment, unit: entry.configuration.unit)
          ) { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("Reset water total")
        }
      }
    }.foregroundStyle(.white).containerBackground(for: .widget) {
      LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
    }.accessibilityElement(children: .contain)
  }

  private var unavailableMessage: String {
    switch entry.availability {
    case .unavailable:
      return "Storage unavailable"
    case .invalid:
      return "Check water setup"
    case .setup:
      return "Configure water goal"
    case .live:
      return ""
    }
  }
}
struct StandbyDeskDashboardWaterGoalWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: WidgetIdentifiers.waterGoal, intent: WaterGoalConfiguration.self,
      provider: WaterGoalProvider()
    ) { WaterGoalView(entry: $0) }.configurationDisplayName("Water Goal").description(
      "Log a daily water total."
    ).supportedFamilies([.systemSmall])
  }
}
