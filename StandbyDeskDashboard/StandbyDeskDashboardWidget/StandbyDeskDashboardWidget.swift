import SwiftUI
import WidgetKit

struct FoundationWidgetEntry: TimelineEntry {
    let date: Date
}

struct FoundationWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> FoundationWidgetEntry {
        FoundationWidgetEntry(date: .now)
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (FoundationWidgetEntry) -> Void
    ) {
        completion(FoundationWidgetEntry(date: .now))
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<FoundationWidgetEntry>) -> Void
    ) {
        completion(Timeline(entries: [FoundationWidgetEntry(date: .now)], policy: .never))
    }
}

struct FoundationWidgetView: View {
    let entry: FoundationWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "clock")
                .font(.title2)
                .accessibilityHidden(true)

            Spacer()

            Text(entry.date, format: .dateTime.hour().minute())
                .font(.title.bold())
                .minimumScaleFactor(0.75)

            Text("Local time")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) {
            Color(.systemBackground)
        }
    }
}

struct StandbyDeskDashboardFoundationWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetIdentifiers.foundation, provider: FoundationWidgetProvider()) { entry in
            FoundationWidgetView(entry: entry)
        }
        .configurationDisplayName("Desk Clock Preview")
        .description("Preview the clock surface for your desk dashboard.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct StandbyDeskDashboardWidgetBundle: WidgetBundle {
    var body: some Widget {
        StandbyDeskDashboardFoundationWidget()
    }
}

struct FoundationWidgetView_Previews: PreviewProvider {
    static var previews: some View {
        FoundationWidgetView(
            entry: FoundationWidgetEntry(date: Date(timeIntervalSince1970: 1_700_000_000))
        )
        .previewContext(WidgetPreviewContext(family: .systemSmall))
    }
}
