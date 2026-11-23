import AppIntents
import SwiftUI
import WidgetKit

struct RoutineChecklistWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Routine Checklist Configuration"
    static let description = IntentDescription("Configure a recurring checklist with up to four items.")
    @Parameter(title: "Routine", default: "Morning routine") var routine: String
    @Parameter(title: "Item 1", default: "Drink water") var item1: String
    @Parameter(title: "Item 2", default: "Review priorities") var item2: String
    @Parameter(title: "Item 3", default: "Clear desk") var item3: String
    @Parameter(title: "Item 4", default: "Start focus timer") var item4: String
    init() { routine = "Morning routine"; item1 = "Drink water"; item2 = "Review priorities"; item3 = "Clear desk"; item4 = "Start focus timer" }
    var items: [String] { [item1, item2, item3, item4].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
}
struct RoutineChecklistWidgetEntry: TimelineEntry { let date: Date; let configuration: RoutineChecklistWidgetConfigurationIntent; let completed: Set<String> }
struct RoutineChecklistWidgetProvider: AppIntentTimelineProvider {
    private let store = WidgetUtilityStateStore()
    func placeholder(in context: Context) -> RoutineChecklistWidgetEntry { RoutineChecklistWidgetEntry(date: .now, configuration: RoutineChecklistWidgetConfigurationIntent(), completed: [WidgetUtilityStateStore.normalizedKey("Drink water")]) }
    func snapshot(for configuration: RoutineChecklistWidgetConfigurationIntent, in context: Context) async -> RoutineChecklistWidgetEntry { makeEntry(configuration, preview: context.isPreview) }
    func timeline(for configuration: RoutineChecklistWidgetConfigurationIntent, in context: Context) async -> Timeline<RoutineChecklistWidgetEntry> { let now = Date.now; return Timeline(entries: [makeEntry(configuration, preview: false)], policy: .after(WidgetUtilityStateStore.nextMidnight(after: now))) }
    private func makeEntry(_ configuration: RoutineChecklistWidgetConfigurationIntent, preview: Bool) -> RoutineChecklistWidgetEntry { let completed = preview ? [WidgetUtilityStateStore.normalizedKey(configuration.items.first ?? "")] : store.routine(for: configuration.routine, items: configuration.items).completedKeys; return RoutineChecklistWidgetEntry(date: .now, configuration: configuration, completed: Set(completed)) }
}
struct ToggleRoutineItemIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Routine Item"; static let isDiscoverable = false
    @Parameter(title: "Routine") var routine: String; @Parameter(title: "Item") var item: String; @Parameter(title: "Items") var items: [String]
    init() { routine = ""; item = ""; items = [] }; init(routine: String, item: String, items: [String]) { self.routine = routine; self.item = item; self.items = items }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().toggleRoutineItem(item, title: routine, items: items); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.routineChecklist); return .result() }
}
struct ResetRoutineIntent: AppIntent {
    static let title: LocalizedStringResource = "Reset Routine"; static let isDiscoverable = false
    @Parameter(title: "Routine") var routine: String
    init() { routine = "" }; init(routine: String) { self.routine = routine }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().resetRoutine(title: routine); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.routineChecklist); return .result() }
}
struct RoutineChecklistWidgetView: View {
    let entry: RoutineChecklistWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Label(entry.configuration.routine, systemImage: "list.bullet.clipboard").font(.headline).lineLimit(1); Spacer(); Text("\(entry.completed.count)/\(entry.configuration.items.count)").font(.caption.monospacedDigit()) }
            ForEach(entry.configuration.items, id: \.self) { item in Button(intent: ToggleRoutineItemIntent(routine: entry.configuration.routine, item: item, items: entry.configuration.items)) { Label(item, systemImage: entry.completed.contains(WidgetUtilityStateStore.normalizedKey(item)) ? "checkmark.circle.fill" : "circle").font(.caption).lineLimit(1) }.buttonStyle(.plain).accessibilityLabel("\(entry.completed.contains(WidgetUtilityStateStore.normalizedKey(item)) ? "Completed" : "Incomplete"), \(item)") }
            Spacer(minLength: 0); Button(intent: ResetRoutineIntent(routine: entry.configuration.routine)) { Label("Reset", systemImage: "arrow.counterclockwise").font(.caption) }.buttonStyle(.plain)
        }.foregroundStyle(.white).containerBackground(for: .widget) { LinearGradient(colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing) }.accessibilityElement(children: .contain)
    }
}
struct StandbyDeskDashboardRoutineChecklistWidget: Widget {
    var body: some WidgetConfiguration { AppIntentConfiguration(kind: WidgetIdentifiers.routineChecklist, intent: RoutineChecklistWidgetConfigurationIntent.self, provider: RoutineChecklistWidgetProvider()) { entry in RoutineChecklistWidgetView(entry: entry) }.configurationDisplayName("Routine Checklist").description("Run a recurring routine with one-tap checklist controls.").supportedFamilies([.systemSmall]) }
}
