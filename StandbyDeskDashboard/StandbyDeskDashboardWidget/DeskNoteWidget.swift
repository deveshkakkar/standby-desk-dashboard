import AppIntents
import SwiftUI
import WidgetKit

struct DeskNoteWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Desk Note Configuration"
    static let description = IntentDescription("Write a short note to keep visible.")

    @Parameter(title: "Title", default: "Remember")
    var title: String

    @Parameter(title: "Note", default: "Write the next important thing here.")
    var note: String

    init() {
        title = "Remember"
        note = "Write the next important thing here."
    }
}

struct DeskNoteWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: DeskNoteWidgetConfigurationIntent
}

struct DeskNoteWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DeskNoteWidgetEntry {
        DeskNoteWidgetEntry(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            configuration: DeskNoteWidgetConfigurationIntent()
        )
    }

    func snapshot(
        for configuration: DeskNoteWidgetConfigurationIntent,
        in context: Context
    ) async -> DeskNoteWidgetEntry {
        DeskNoteWidgetEntry(date: .now, configuration: configuration)
    }

    func timeline(
        for configuration: DeskNoteWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<DeskNoteWidgetEntry> {
        Timeline(entries: [DeskNoteWidgetEntry(date: .now, configuration: configuration)], policy: .never)
    }
}

struct DeskNoteWidgetView: View {
    let entry: DeskNoteWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "note.text")
                    .accessibilityHidden(true)
                Text(entry.configuration.title)
                    .font(.headline)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(entry.configuration.note)
                .font(.system(.body, design: .rounded, weight: .medium))
                .lineLimit(6)
                .minimumScaleFactor(0.72)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) { Color(.systemYellow).opacity(0.82) }
    }
}

struct StandbyDeskDashboardDeskNoteWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.deskNote,
            intent: DeskNoteWidgetConfigurationIntent.self,
            provider: DeskNoteWidgetProvider()
        ) { entry in
            DeskNoteWidgetView(entry: entry)
        }
        .configurationDisplayName("Desk Note")
        .description("Keep a short instruction, reminder, or reference visible on your desk.")
        .supportedFamilies([.systemSmall])
    }
}
