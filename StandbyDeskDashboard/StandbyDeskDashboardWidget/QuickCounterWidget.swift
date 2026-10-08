import AppIntents
import SwiftUI
import WidgetKit

struct QuickCounterWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Quick Counter Configuration"
    static let description = IntentDescription("Configure a label, positive step, and optional goal.")
    @Parameter(title: "Label", default: "Glasses of water") var label: String
    @Parameter(title: "Step", default: 1) var step: Int
    @Parameter(title: "Goal", default: 0) var goal: Int
    init() { label = "Glasses of water"; step = 1; goal = 0 }
}

struct QuickCounterWidgetEntry: TimelineEntry { let date: Date; let configuration: QuickCounterWidgetConfigurationIntent; let record: WidgetCounterRecord }

struct QuickCounterWidgetProvider: AppIntentTimelineProvider {
    private let store = WidgetUtilityStateStore()
    func placeholder(in context: Context) -> QuickCounterWidgetEntry { QuickCounterWidgetEntry(date: .now, configuration: QuickCounterWidgetConfigurationIntent(), record: WidgetCounterRecord(count: 3, updatedAt: .now)) }
    func snapshot(for configuration: QuickCounterWidgetConfigurationIntent, in context: Context) async -> QuickCounterWidgetEntry { makeEntry(configuration, preview: context.isPreview) }
    func timeline(for configuration: QuickCounterWidgetConfigurationIntent, in context: Context) async -> Timeline<QuickCounterWidgetEntry> { Timeline(entries: [makeEntry(configuration, preview: false)], policy: .after(.now.addingTimeInterval(3_600))) }
    private func makeEntry(_ configuration: QuickCounterWidgetConfigurationIntent, preview: Bool) -> QuickCounterWidgetEntry { QuickCounterWidgetEntry(date: .now, configuration: configuration, record: preview ? WidgetCounterRecord(count: 3, updatedAt: .now) : store.counter(for: configuration.label)) }
}

struct IncrementCounterIntent: AppIntent {
    static let title: LocalizedStringResource = "Increment Counter"; static let isDiscoverable = false
    @Parameter(title: "Label") var label: String
    @Parameter(title: "Step") var step: Int
    @Parameter(title: "Goal") var goal: Int
    init() { label = ""; step = 1; goal = 0 }
    init(label: String, step: Int, goal: Int) { self.label = label; self.step = step; self.goal = goal }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().updateCounter(for: label, step: step, goal: goal, operation: .increment); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.quickCounter); return .result() }
}
struct DecrementCounterIntent: AppIntent {
    static let title: LocalizedStringResource = "Decrement Counter"; static let isDiscoverable = false
    @Parameter(title: "Label") var label: String; @Parameter(title: "Step") var step: Int; @Parameter(title: "Goal") var goal: Int
    init() { label = ""; step = 1; goal = 0 }; init(label: String, step: Int, goal: Int) { self.label = label; self.step = step; self.goal = goal }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().updateCounter(for: label, step: step, goal: goal, operation: .decrement); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.quickCounter); return .result() }
}
struct ResetCounterIntent: AppIntent {
    static let title: LocalizedStringResource = "Reset Counter"; static let isDiscoverable = false
    @Parameter(title: "Label") var label: String; @Parameter(title: "Step") var step: Int; @Parameter(title: "Goal") var goal: Int
    init() { label = ""; step = 1; goal = 0 }; init(label: String, step: Int, goal: Int) { self.label = label; self.step = step; self.goal = goal }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().updateCounter(for: label, step: step, goal: goal, operation: .reset); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.quickCounter); return .result() }
}

struct QuickCounterWidgetView: View {
    let entry: QuickCounterWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(entry.configuration.label, systemImage: "plus.forwardslash.minus").font(.headline).lineLimit(1)
            Spacer(minLength: 0)
            Text("\(entry.record.count)").font(.system(.largeTitle, design: .rounded, weight: .bold)).monospacedDigit()
            if entry.configuration.goal > 0 { ProgressView(value: Double(entry.record.count), total: Double(entry.configuration.goal)).tint(.white); Text("Goal \(entry.configuration.goal)").font(.caption) }
            HStack { Button(intent: DecrementCounterIntent(label: entry.configuration.label, step: entry.configuration.step, goal: entry.configuration.goal)) { Image(systemName: "minus.circle") }.accessibilityLabel("Decrease count"); Button(intent: IncrementCounterIntent(label: entry.configuration.label, step: entry.configuration.step, goal: entry.configuration.goal)) { Image(systemName: "plus.circle.fill") }.accessibilityLabel("Increase count"); Button(intent: ResetCounterIntent(label: entry.configuration.label, step: entry.configuration.step, goal: entry.configuration.goal)) { Image(systemName: "arrow.counterclockwise") }.accessibilityLabel("Reset count") }.font(.title2).buttonStyle(.plain)
        }.foregroundStyle(.white).containerBackground(for: .widget) { LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing) }.accessibilityElement(children: .contain)
    }
}
struct StandbyDeskDashboardQuickCounterWidget: Widget {
    var body: some WidgetConfiguration { AppIntentConfiguration(kind: WidgetIdentifiers.quickCounter, intent: QuickCounterWidgetConfigurationIntent.self, provider: QuickCounterWidgetProvider()) { entry in QuickCounterWidgetView(entry: entry) }.configurationDisplayName("Quick Counter").description("Log a repeated count with one-tap controls.").supportedFamilies([.systemSmall]) }
}
