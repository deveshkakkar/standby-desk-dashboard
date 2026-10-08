import AppIntents
import SwiftUI
import WidgetKit

struct DeskLauncherWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Desk Launcher Configuration"
    static let description = IntentDescription("Configure four app, web, or shortcut destinations.")
    @Parameter(title: "Label 1", default: "Focus") var label1: String; @Parameter(title: "Destination 1", default: "shortcuts://run-shortcut?name=Focus") var destination1: String
    @Parameter(title: "Label 2", default: "Notes") var label2: String; @Parameter(title: "Destination 2", default: "") var destination2: String
    @Parameter(title: "Label 3", default: "Calendar") var label3: String; @Parameter(title: "Destination 3", default: "") var destination3: String
    @Parameter(title: "Label 4", default: "Tasks") var label4: String; @Parameter(title: "Destination 4", default: "") var destination4: String
    init() { label1 = "Focus"; destination1 = "shortcuts://run-shortcut?name=Focus"; label2 = "Notes"; destination2 = ""; label3 = "Calendar"; destination3 = ""; label4 = "Tasks"; destination4 = "" }
    var entries: [(String, URL?)] { [(label1, WidgetDestinationURL.normalized(destination1)), (label2, WidgetDestinationURL.normalized(destination2)), (label3, WidgetDestinationURL.normalized(destination3)), (label4, WidgetDestinationURL.normalized(destination4))] }
}
struct DeskLauncherWidgetEntry: TimelineEntry { let date: Date; let configuration: DeskLauncherWidgetConfigurationIntent }
struct DeskLauncherWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DeskLauncherWidgetEntry { DeskLauncherWidgetEntry(date: .now, configuration: DeskLauncherWidgetConfigurationIntent()) }
    func snapshot(for configuration: DeskLauncherWidgetConfigurationIntent, in context: Context) async -> DeskLauncherWidgetEntry { DeskLauncherWidgetEntry(date: .now, configuration: configuration) }
    func timeline(for configuration: DeskLauncherWidgetConfigurationIntent, in context: Context) async -> Timeline<DeskLauncherWidgetEntry> { Timeline(entries: [DeskLauncherWidgetEntry(date: .now, configuration: configuration)], policy: .never) }
}
struct DeskLauncherWidgetView: View {
    let entry: DeskLauncherWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Desk launcher", systemImage: "arrow.up.forward.app").font(.headline)
            Spacer(minLength: 0)
            ForEach(Array(entry.configuration.entries.enumerated()), id: \.offset) { _, item in
                if let url = item.1 { Link(destination: url) { Label(item.0, systemImage: "arrow.up.forward").font(.caption).lineLimit(1) } } else { Label(item.0, systemImage: "slash.circle").font(.caption).foregroundStyle(.secondary).lineLimit(1).accessibilityValue("Unavailable") }
            }
        }.containerBackground(for: .widget) { Color(.secondarySystemBackground) }.accessibilityElement(children: .contain)
    }
}
struct StandbyDeskDashboardDeskLauncherWidget: Widget {
    var body: some WidgetConfiguration { AppIntentConfiguration(kind: WidgetIdentifiers.deskLauncher, intent: DeskLauncherWidgetConfigurationIntent.self, provider: DeskLauncherWidgetProvider()) { entry in DeskLauncherWidgetView(entry: entry) }.configurationDisplayName("Desk Launcher").description("Open four configurable apps, URLs, or shortcuts.").supportedFamilies([.systemSmall]) }
}
