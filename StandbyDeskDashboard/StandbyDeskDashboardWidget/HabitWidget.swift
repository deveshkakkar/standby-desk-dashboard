import AppIntents
import SwiftUI
import WidgetKit

struct HabitWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Habit Configuration"
    static let description = IntentDescription("Choose the daily habit to track.")

    @Parameter(title: "Habit", default: "Read for 20 minutes")
    var habit: String

    init() {
        habit = "Read for 20 minutes"
    }
}

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Habit Check-in"
    static let isDiscoverable = false

    @Parameter(title: "Habit")
    var habit: String

    init() {
        habit = ""
    }

    init(habit: String) {
        self.habit = habit
    }

    func perform() async throws -> some IntentResult {
        try WidgetInteractionStateStore().toggleHabit(habit)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.habit)
        return .result()
    }
}

struct HabitWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: HabitWidgetConfigurationIntent
    let isComplete: Bool
    let streak: Int
}

struct HabitWidgetProvider: AppIntentTimelineProvider {
    private let store = WidgetInteractionStateStore()

    func placeholder(in context: Context) -> HabitWidgetEntry {
        HabitWidgetEntry(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            configuration: HabitWidgetConfigurationIntent(),
            isComplete: false,
            streak: 4
        )
    }

    func snapshot(
        for configuration: HabitWidgetConfigurationIntent,
        in context: Context
    ) async -> HabitWidgetEntry {
        makeEntry(configuration: configuration, date: .now, preview: context.isPreview)
    }

    func timeline(
        for configuration: HabitWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<HabitWidgetEntry> {
        let now = Date.now
        return Timeline(
            entries: [makeEntry(configuration: configuration, date: now, preview: false)],
            policy: .after(WidgetInteractionStateStore.nextMidnight(after: now))
        )
    }

    private func makeEntry(
        configuration: HabitWidgetConfigurationIntent,
        date: Date,
        preview: Bool
    ) -> HabitWidgetEntry {
        HabitWidgetEntry(
            date: date,
            configuration: configuration,
            isComplete: preview ? false : store.isHabitComplete(configuration.habit, on: date),
            streak: preview ? 4 : store.habitStreak(configuration.habit, through: date)
        )
    }
}

struct HabitWidgetView: View {
    let entry: HabitWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Daily habit", systemImage: "flame.fill")
                .font(.headline)

            Spacer(minLength: 0)

            Text(entry.configuration.habit)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .lineLimit(3)
                .minimumScaleFactor(0.72)

            HStack {
                Label("\(entry.streak) day streak", systemImage: "bolt.fill")
                    .font(.caption.weight(.semibold))
                Spacer()
                Button(intent: ToggleHabitIntent(habit: entry.configuration.habit)) {
                    Image(systemName: entry.isComplete ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.isComplete ? "Undo today's check-in" : "Complete habit for today")
            }
        }
        .foregroundStyle(.white)
        .widgetAccentable()
        .containerBackground(for: .widget) {
            LinearGradient(colors: [.green, .teal], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct StandbyDeskDashboardHabitWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.habit,
            intent: HabitWidgetConfigurationIntent.self,
            provider: HabitWidgetProvider()
        ) { entry in
            HabitWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Check-in")
        .description("Keep one daily habit visible, check it off, and maintain a streak.")
        .supportedFamilies([.systemSmall])
    }
}
