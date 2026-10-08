import AppIntents
import SwiftUI
import WidgetKit

struct LastDoneWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Last Done Configuration"
    static let description = IntentDescription("Track when an irregular activity was last completed.")
    @Parameter(title: "Activity", default: "Water filter") var activity: String
    init() { activity = "Water filter" }
}
struct LastDoneWidgetEntry: TimelineEntry { let date: Date; let configuration: LastDoneWidgetConfigurationIntent; let completedAt: Date? }
struct LastDoneWidgetProvider: AppIntentTimelineProvider {
    private let store = WidgetUtilityStateStore()
    func placeholder(in context: Context) -> LastDoneWidgetEntry { LastDoneWidgetEntry(date: .now, configuration: LastDoneWidgetConfigurationIntent(), completedAt: .now.addingTimeInterval(-86_400)) }
    func snapshot(for configuration: LastDoneWidgetConfigurationIntent, in context: Context) async -> LastDoneWidgetEntry { makeEntry(configuration, preview: context.isPreview) }
    func timeline(for configuration: LastDoneWidgetConfigurationIntent, in context: Context) async -> Timeline<LastDoneWidgetEntry> { Timeline(entries: [makeEntry(configuration, preview: false)], policy: .after(.now.addingTimeInterval(3_600))) }
    private func makeEntry(_ configuration: LastDoneWidgetConfigurationIntent, preview: Bool) -> LastDoneWidgetEntry { LastDoneWidgetEntry(date: .now, configuration: configuration, completedAt: preview ? .now.addingTimeInterval(-86_400) : store.lastDone(for: configuration.activity).completedAt) }
}
struct MarkLastDoneIntent: AppIntent {
    static let title: LocalizedStringResource = "Done Now"; static let isDiscoverable = false
    @Parameter(title: "Activity") var activity: String
    init() { activity = "" }; init(activity: String) { self.activity = activity }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().setLastDone(for: activity, date: .now); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.lastDone); return .result() }
}
struct ClearLastDoneIntent: AppIntent {
    static let title: LocalizedStringResource = "Clear Last Done"; static let isDiscoverable = false
    @Parameter(title: "Activity") var activity: String
    init() { activity = "" }; init(activity: String) { self.activity = activity }
    func perform() async throws -> some IntentResult { try WidgetUtilityStateStore().setLastDone(for: activity, date: nil); WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.lastDone); return .result() }
}
struct LastDoneWidgetView: View {
    let entry: LastDoneWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Last done", systemImage: "checkmark.seal").font(.headline)
            Spacer(minLength: 0)
            Text(entry.configuration.activity).font(.system(.title3, design: .rounded, weight: .bold)).lineLimit(2)
            if let date = entry.completedAt { Text(date, style: .relative).font(.title3.weight(.semibold)); Text(date, format: .dateTime.month().day().hour().minute()).font(.caption) } else { Text("Never done").font(.title3.weight(.semibold)) }
            HStack { Button(intent: MarkLastDoneIntent(activity: entry.configuration.activity)) { Label("Done", systemImage: "checkmark") }.labelStyle(.iconOnly).accessibilityLabel("Mark done now"); Button(intent: ClearLastDoneIntent(activity: entry.configuration.activity)) { Image(systemName: "xmark.circle") }.accessibilityLabel("Clear last done") }.buttonStyle(.plain)
        }.foregroundStyle(.white).containerBackground(for: .widget) { LinearGradient(colors: [.teal, .green], startPoint: .topLeading, endPoint: .bottomTrailing) }.accessibilityElement(children: .contain)
    }
}
struct StandbyDeskDashboardLastDoneWidget: Widget {
    var body: some WidgetConfiguration { AppIntentConfiguration(kind: WidgetIdentifiers.lastDone, intent: LastDoneWidgetConfigurationIntent.self, provider: LastDoneWidgetProvider()) { entry in LastDoneWidgetView(entry: entry) }.configurationDisplayName("Last Done").description("See when an irregular activity was last completed.").supportedFamilies([.systemSmall]) }
}
