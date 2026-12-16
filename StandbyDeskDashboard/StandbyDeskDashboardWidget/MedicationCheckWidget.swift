import AppIntents
import SwiftUI
import WidgetKit

struct MedicationConfiguration: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Medication Check"
  @Parameter(title: "Profile", default: "default") var profile: String
  @Parameter(title: "Display label", default: "Medication") var label: String
  init() {
    profile = "default"
    label = "Medication"
  }
}
struct MarkMedicationTaken: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Mark Taken"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Label") var label: String
  init() {
    profile = "default"
    label = "Medication"
  }
  init(profile: String, label: String) {
    self.profile = profile
    self.label = label
  }
  func perform() async throws -> some IntentResult {
    guard !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw CompetitorGapStoreError.invalid
    }
    let store = MedicationCheckStore(profile: profile)
    _ = try store.update(default: MedicationCheckState(dayKey: FeatureCalendar.dayKey(.now), label: label)) { state in state.label = label; state.taken = true }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.medicationCheck)
    return .result()
  }
}
struct UndoMedicationTaken: AppIntent {
  static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
  static let title: LocalizedStringResource = "Undo Taken"
  static let isDiscoverable = false
  @Parameter(title: "Profile") var profile: String
  @Parameter(title: "Label") var label: String
  init() {
    profile = "default"
    label = "Medication"
  }
  init(profile: String, label: String) {
    self.profile = profile
    self.label = label
  }
  func perform() async throws -> some IntentResult {
    guard !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      throw CompetitorGapStoreError.invalid
    }
    let store = MedicationCheckStore(profile: profile)
    _ = try store.update(default: MedicationCheckState(dayKey: FeatureCalendar.dayKey(.now), label: label)) { state in state.label = label; state.taken = false }
    WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.medicationCheck)
    return .result()
  }
}
struct MedicationCheckEntry: TimelineEntry {
  let date: Date
  let state: MedicationCheckState
  let configuration: MedicationConfiguration
  let availability: CompetitorGapAvailability
}
struct MedicationCheckProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> MedicationCheckEntry {
    MedicationCheckEntry(
      date: .now,
      state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(.now), label: "Medication"),
      configuration: MedicationConfiguration(), availability: .setup)
  }
  func snapshot(for configuration: MedicationConfiguration, in context: Context) async
    -> MedicationCheckEntry
  { make(configuration, date: .now, preview: context.isPreview) }
  func timeline(for configuration: MedicationConfiguration, in context: Context) async -> Timeline<
    MedicationCheckEntry
  > {
    Timeline(
      entries: [make(configuration, date: .now, preview: false)],
      policy: .after(FeatureCalendar.nextDay(.now)))
  }
  private func make(_ c: MedicationConfiguration, date: Date, preview: Bool) -> MedicationCheckEntry
  {
    guard !c.profile.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      !c.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      return MedicationCheckEntry(
        date: date,
        state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(date), label: c.label),
        configuration: c, availability: .invalid)
    }
    if preview {
      return MedicationCheckEntry(
        date: date,
        state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(date), label: c.label),
        configuration: c, availability: .setup)
    }
    switch MedicationCheckStore(profile: c.profile).loadResult(date) {
    case .value(var state):
      state.label = c.label
      return MedicationCheckEntry(date: date, state: state, configuration: c, availability: .live)
    case .missing:
      return MedicationCheckEntry(
        date: date,
        state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(date), label: c.label),
        configuration: c, availability: .live)
    case .unavailable:
      return MedicationCheckEntry(
        date: date,
        state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(date), label: c.label),
        configuration: c, availability: .unavailable)
    case .invalid, .unsupportedVersion:
      return MedicationCheckEntry(
        date: date,
        state: MedicationCheckState(dayKey: FeatureCalendar.dayKey(date), label: c.label),
        configuration: c, availability: .invalid)
    }
  }
}
struct MedicationCheckView: View {
  let entry: MedicationCheckEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Label("Medication Check", systemImage: "pills.fill").font(.headline)
      Spacer(minLength: 0)
      if entry.availability != .live {
        Text(unavailableMessage).font(.headline)
      } else {
        Text(entry.configuration.label).font(.title3.bold()).lineLimit(1)
        Text(entry.date.formatted(date: .abbreviated, time: .omitted)).font(.caption2)
        Text(entry.state.taken ? "Taken" : "Not taken").font(.headline)
        Text("Logging aid — not medical advice").font(.caption2)
        HStack {
          Button(
            intent: MarkMedicationTaken(
              profile: entry.configuration.profile, label: entry.configuration.label)
          ) { Text("Taken") }.accessibilityLabel("Mark medication taken")
          Button(
            intent: UndoMedicationTaken(
              profile: entry.configuration.profile, label: entry.configuration.label)
          ) { Text("Undo") }.accessibilityLabel("Undo medication taken")
        }
      }
    }.foregroundStyle(.white).containerBackground(for: .widget) {
      LinearGradient(
        colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
    }.accessibilityElement(children: .contain)
  }

  private var unavailableMessage: String {
    switch entry.availability {
    case .unavailable:
      return "Storage unavailable"
    case .invalid:
      return "Check medication setup"
    case .setup:
      return "Configure medication"
    case .live:
      return ""
    }
  }
}
struct StandbyDeskDashboardMedicationCheckWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: WidgetIdentifiers.medicationCheck, intent: MedicationConfiguration.self,
      provider: MedicationCheckProvider()
    ) { MedicationCheckView(entry: $0) }.configurationDisplayName("Medication Check").description(
      "Record one daily logging check-in."
    ).supportedFamilies([.systemSmall])
  }
}
