import AppIntents
import SwiftUI
import WidgetKit

struct QuickExpenseConfiguration: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Quick Expense"
  @Parameter(title: "Profile", default: "default") var profile: String
  @Parameter(title: "Currency", default: "USD") var currency: String
  @Parameter(title: "Monthly budget", default: 500.0) var budget: Double
  @Parameter(title: "Preset one", default: 5.0) var presetOne: Double
  @Parameter(title: "Preset two", default: 10.0) var presetTwo: Double
  @Parameter(title: "Preset three", default: 20.0) var presetThree: Double
  init() {
    profile = "default"
    currency = "USD"
    budget = 500
    presetOne = 5
    presetTwo = 10
    presetThree = 20
  }
  var presets: [Double] { [presetOne, presetTwo, presetThree].filter { $0 > 0 } }
}
struct AddPresetExpense: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Add Expense"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Amount") var amount: Double
  @Parameter(title: "Allowed presets") var allowedPresets: [Double]
  @Parameter(title: "Budget") var budget: Double
  @Parameter(title: "Currency") var currency: String
  init() {
    profile = "default"
    amount = 5
    allowedPresets = [5, 10, 20]
    budget = 500
    currency = "USD"
  }
  init(profile: String, amount: Double, allowedPresets: [Double], budget: Double, currency: String)
  {
    self.profile = profile
    self.amount = amount
    self.allowedPresets = allowedPresets
    self.budget = budget
    self.currency = currency
  }
  func perform() async throws -> some IntentResult {
    guard budget > 0, currency.count == 3, currency.allSatisfy({ $0.isLetter }), amount > 0,
      allowedPresets.count == 3, allowedPresets.allSatisfy({ $0 > 0 }),
      allowedPresets.contains(where: { abs($0 - amount) < 0.001 })
    else { throw CompetitorGapStoreError.invalid }
    let store = QuickExpenseStore(profile: profile)
    _ = try store.update(default: QuickExpenseState(
        monthKey: FeatureCalendar.monthKey(.now), budget: Decimal(budget), currencyCode: currency,
        presets: allowedPresets.map { Decimal($0) }))
    { state in
      state.budget = Decimal(budget); state.currencyCode = currency; state.presets = allowedPresets.map { Decimal($0) }
      state.expenses.append(ExpenseRecord(amount: Decimal(amount), date: .now))
    }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.quickExpense)
    return .result()
  }
}
struct UndoLastExpense: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Undo Expense"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Budget") var budget: Double
  @Parameter(title: "Currency") var currency: String
  @Parameter(title: "Allowed presets") var allowedPresets: [Double]
  init() {
    profile = "default"
    budget = 500
    currency = "USD"
    allowedPresets = [5, 10, 20]
  }
  init(
    profile: String, budget: Double = 500, currency: String = "USD",
    allowedPresets: [Double] = [5, 10, 20]
  ) {
    self.profile = profile
    self.budget = budget
    self.currency = currency
    self.allowedPresets = allowedPresets
  }
  func perform() async throws -> some IntentResult {
    guard budget > 0, currency.count == 3, allowedPresets.count == 3,
      allowedPresets.allSatisfy({ $0 > 0 })
    else { throw CompetitorGapStoreError.invalid }
    let store = QuickExpenseStore(profile: profile)
    _ = try store.update(default: QuickExpenseState(
        monthKey: FeatureCalendar.monthKey(.now), budget: Decimal(budget), currencyCode: currency,
        presets: allowedPresets.map { Decimal($0) }))
    { state in _ = state.expenses.popLast() }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.quickExpense)
    return .result()
  }
}
struct QuickExpenseEntry: TimelineEntry {
  let date: Date
  let state: QuickExpenseState
  let configuration: QuickExpenseConfiguration
  let availability: CompetitorGapAvailability
}
struct QuickExpenseProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> QuickExpenseEntry {
    QuickExpenseEntry(
      date: .now, state: QuickExpenseState(monthKey: FeatureCalendar.monthKey(.now)),
      configuration: QuickExpenseConfiguration(), availability: .setup)
  }
  func snapshot(for configuration: QuickExpenseConfiguration, in context: Context) async
    -> QuickExpenseEntry
  { make(configuration, date: .now, preview: context.isPreview) }
  func timeline(for configuration: QuickExpenseConfiguration, in context: Context) async
    -> Timeline<QuickExpenseEntry>
  {
    Timeline(
      entries: [make(configuration, date: .now, preview: false)],
      policy: .after(FeatureCalendar.nextMonth(.now)))
  }
  private func make(_ c: QuickExpenseConfiguration, date: Date, preview: Bool) -> QuickExpenseEntry
  {
    guard c.budget > 0, !c.profile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      c.currency.count == 3, c.currency.allSatisfy({ $0.isLetter }), c.presets.count == 3,
      c.presets.allSatisfy({ $0 > 0 })
    else {
      return QuickExpenseEntry(
        date: date, state: QuickExpenseState(monthKey: FeatureCalendar.monthKey(date)),
        configuration: c, availability: .invalid)
    }
    if preview {
      return QuickExpenseEntry(
        date: date, state: QuickExpenseState(monthKey: FeatureCalendar.monthKey(date)),
        configuration: c, availability: .setup)
    }
    switch QuickExpenseStore(profile: c.profile).loadResult(date) {
    case .value(var state):
      state.budget = Decimal(c.budget)
      state.currencyCode = c.currency
      state.presets = c.presets.map { Decimal($0) }
      return QuickExpenseEntry(date: date, state: state, configuration: c, availability: .live)
    case .missing:
      return QuickExpenseEntry(
        date: date,
        state: QuickExpenseState(
          monthKey: FeatureCalendar.monthKey(date), budget: Decimal(c.budget),
          currencyCode: c.currency, presets: c.presets.map { Decimal($0) }), configuration: c,
        availability: .live)
    case .unavailable:
      return QuickExpenseEntry(
        date: date, state: QuickExpenseState(monthKey: FeatureCalendar.monthKey(date)),
        configuration: c, availability: .unavailable)
    case .invalid, .unsupportedVersion:
      return QuickExpenseEntry(
        date: date, state: QuickExpenseState(monthKey: FeatureCalendar.monthKey(date)),
        configuration: c, availability: .invalid)
    }
  }
}
struct QuickExpenseView: View {
  let entry: QuickExpenseEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Label("Quick Expense", systemImage: "dollarsign.circle.fill").font(.headline)
      if entry.availability != .live {
        Text(unavailableMessage).font(.headline)
      } else {
        Text(entry.state.spent.formatted(.currency(code: entry.state.currencyCode))).font(
          .title2.bold())
        Text("of \(entry.state.budget.formatted(.currency(code: entry.state.currencyCode)))").font(
          .caption)
        ProgressView(
          value: min(
            NSDecimalNumber(decimal: entry.state.spent).doubleValue
              / max(NSDecimalNumber(decimal: entry.state.budget).doubleValue, 1), 1))
        HStack {
          ForEach(Array(entry.configuration.presets.enumerated()), id: \.offset) { _, amount in
            Button(
              intent: AddPresetExpense(
                profile: entry.configuration.profile, amount: amount,
                allowedPresets: entry.configuration.presets, budget: entry.configuration.budget,
                currency: entry.configuration.currency)
            ) { Text(amount.formatted(.currency(code: entry.state.currencyCode))).font(.caption2) }
            .accessibilityLabel("Add expense")
          }
          Button(
            intent: UndoLastExpense(
              profile: entry.configuration.profile, budget: entry.configuration.budget,
              currency: entry.configuration.currency, allowedPresets: entry.configuration.presets)
          ) { Image(systemName: "arrow.uturn.backward") }.accessibilityLabel("Undo latest expense")
        }
      }
    }.foregroundStyle(.white).containerBackground(for: .widget) {
      LinearGradient(colors: [.green, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
    }.accessibilityElement(children: .contain)
  }

  private var unavailableMessage: String {
    switch entry.availability {
    case .unavailable:
      return "Storage unavailable"
    case .invalid:
      return "Check expense setup"
    case .setup:
      return "Configure budget and presets"
    case .live:
      return ""
    }
  }
}
struct StandbyDeskDashboardQuickExpenseWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: WidgetIdentifiers.quickExpense, intent: QuickExpenseConfiguration.self,
      provider: QuickExpenseProvider()
    ) { QuickExpenseView(entry: $0) }.configurationDisplayName("Quick Expense").description(
      "Log preset expenses against a monthly budget."
    ).supportedFamilies([.systemSmall])
  }
}
