import AppIntents
import SwiftUI
import WidgetKit

enum ProgressPeriodOption: String, AppEnum {
    case day
    case week
    case month
    case year

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Progress Period"
    static let caseDisplayRepresentations: [ProgressPeriodOption: DisplayRepresentation] = [
        .day: "Day",
        .week: "Week",
        .month: "Month",
        .year: "Year"
    ]

    var period: WidgetProgressPeriod {
        WidgetProgressPeriod(rawValue: rawValue) ?? .day
    }
}

struct ProgressWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Progress Configuration"
    static let description = IntentDescription("Choose the period to track.")

    @Parameter(title: "Period", default: .day)
    var period: ProgressPeriodOption

    init() {
        period = .day
    }
}

struct ProgressWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: ProgressWidgetConfigurationIntent

    var value: WidgetProgressValue {
        WidgetDateCalculations.progress(through: date, period: configuration.period.period)
    }
}

struct ProgressWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ProgressWidgetEntry {
        ProgressWidgetEntry(date: Date(timeIntervalSince1970: 1_700_000_000), configuration: ProgressWidgetConfigurationIntent())
    }

    func snapshot(
        for configuration: ProgressWidgetConfigurationIntent,
        in context: Context
    ) async -> ProgressWidgetEntry {
        ProgressWidgetEntry(date: .now, configuration: configuration)
    }

    func timeline(
        for configuration: ProgressWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<ProgressWidgetEntry> {
        let now = Date.now
        let entries = (0...16).map { offset in
            ProgressWidgetEntry(
                date: now.addingTimeInterval(TimeInterval(offset * 15 * 60)),
                configuration: configuration
            )
        }
        return Timeline(entries: entries, policy: .atEnd)
    }
}

struct ProgressWidgetView: View {
    let entry: ProgressWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(entry.value.title, systemImage: "chart.donut")
                    .font(.headline)
                Spacer()
                Text("\(entry.value.percentage)%")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
            }

            Spacer(minLength: 0)

            Gauge(value: entry.value.fraction) {
                Text(entry.value.title)
            } currentValueLabel: {
                Text("\(entry.value.percentage)")
                    .font(.system(.title2, design: .rounded, weight: .bold))
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(.cyan)
            .frame(maxWidth: .infinity)

            Text(entry.value.detail)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.value.title) progress")
        .accessibilityValue("\(entry.value.percentage) percent")
        .containerBackground(for: .widget) { Color(.secondarySystemBackground) }
    }
}

struct StandbyDeskDashboardProgressWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.progress,
            intent: ProgressWidgetConfigurationIntent.self,
            provider: ProgressWidgetProvider()
        ) { entry in
            ProgressWidgetView(entry: entry)
        }
        .configurationDisplayName("Period Progress")
        .description("Track how much of the day, week, month, or year has elapsed.")
        .supportedFamilies([.systemSmall])
    }
}
