import SwiftUI
import WidgetKit

struct DailyFocusWidgetEntry: TimelineEntry {
    let date: Date
    let prompt: String
}

struct DailyFocusWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> DailyFocusWidgetEntry {
        DailyFocusWidgetEntry(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            prompt: "Protect one meaningful hour."
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyFocusWidgetEntry) -> Void) {
        let now = Date.now
        completion(DailyFocusWidgetEntry(date: now, prompt: WidgetDateCalculations.focusPrompt(for: now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyFocusWidgetEntry>) -> Void) {
        let now = Date.now
        let entry = DailyFocusWidgetEntry(date: now, prompt: WidgetDateCalculations.focusPrompt(for: now))
        completion(Timeline(entries: [entry], policy: .after(WidgetDateCalculations.nextMidnight(after: now))))
    }
}

struct DailyFocusWidgetView: View {
    let entry: DailyFocusWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "scope")
                .font(.title2)
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            Text(entry.prompt)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.72)
                .lineLimit(4)

            Text("Daily focus")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) { Color(.secondarySystemBackground) }
    }
}

struct StandbyDeskDashboardDailyFocusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetIdentifiers.dailyFocus, provider: DailyFocusWidgetProvider()) { entry in
            DailyFocusWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily Focus")
        .description("A concise daily prompt for intentional work.")
        .supportedFamilies([.systemSmall])
    }
}
