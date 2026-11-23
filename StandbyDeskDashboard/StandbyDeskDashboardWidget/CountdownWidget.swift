import AppIntents
import SwiftUI
import WidgetKit

struct CountdownWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Countdown Configuration"
    static let description = IntentDescription("Choose a name and target date.")

    @Parameter(title: "Name", default: "Next milestone")
    var name: String

    @Parameter(title: "Target Date")
    var targetDate: Date?

    init() {
        name = "Next milestone"
        targetDate = nil
    }
}

struct CountdownWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: CountdownWidgetConfigurationIntent

    var targetDate: Date {
        configuration.targetDate ?? Calendar.autoupdatingCurrent.date(byAdding: .day, value: 1, to: date) ?? date
    }
}

struct CountdownWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CountdownWidgetEntry {
        CountdownWidgetEntry(date: Date(timeIntervalSince1970: 1_700_000_000), configuration: CountdownWidgetConfigurationIntent())
    }

    func snapshot(
        for configuration: CountdownWidgetConfigurationIntent,
        in context: Context
    ) async -> CountdownWidgetEntry {
        CountdownWidgetEntry(date: .now, configuration: configuration)
    }

    func timeline(
        for configuration: CountdownWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<CountdownWidgetEntry> {
        let now = Date.now
        let entry = CountdownWidgetEntry(date: now, configuration: configuration)
        let refresh = entry.targetDate > now
            ? min(entry.targetDate, now.addingTimeInterval(3_600))
            : WidgetInteractionStateStore.nextMidnight(after: now)
        return Timeline(entries: [entry], policy: .after(refresh))
    }
}

struct CountdownWidgetView: View {
    let entry: CountdownWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Countdown", systemImage: "hourglass")
                .font(.headline)

            Spacer(minLength: 0)

            if entry.targetDate > entry.date {
                Text(entry.targetDate, style: .relative)
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.65)
                    .lineLimit(2)
            } else {
                Text("Today")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
            }

            Text(entry.configuration.name)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
        }
        .foregroundStyle(.white)
        .widgetAccentable()
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct StandbyDeskDashboardCountdownWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.countdown,
            intent: CountdownWidgetConfigurationIntent.self,
            provider: CountdownWidgetProvider()
        ) { entry in
            CountdownWidgetView(entry: entry)
        }
        .configurationDisplayName("Countdown")
        .description("Count down to a deadline, trip, launch, or milestone.")
        .supportedFamilies([.systemSmall])
    }
}
