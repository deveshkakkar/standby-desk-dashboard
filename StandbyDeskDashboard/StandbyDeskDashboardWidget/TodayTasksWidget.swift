import AppIntents
import SwiftUI
import WidgetKit

struct TodayTasksWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Today Tasks Configuration"
    static let description = IntentDescription("Choose up to three tasks to keep visible and check off.")

    @Parameter(title: "Task 1", default: "Choose today's priority")
    var firstTask: String

    @Parameter(title: "Task 2", default: "Finish one open loop")
    var secondTask: String

    @Parameter(title: "Task 3", default: "Plan tomorrow")
    var thirdTask: String

    init() {
        firstTask = "Choose today's priority"
        secondTask = "Finish one open loop"
        thirdTask = "Plan tomorrow"
    }

    var tasks: [String] {
        [firstTask, secondTask, thirdTask].filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

struct ToggleTodayTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Today Task"
    static let isDiscoverable = false

    @Parameter(title: "Task")
    var task: String

    init() {
        task = ""
    }

    init(task: String) {
        self.task = task
    }

    func perform() async throws -> some IntentResult {
        try WidgetInteractionStateStore().toggleTask(task)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetIdentifiers.todayTasks)
        return .result()
    }
}

struct TodayTasksWidgetEntry: TimelineEntry {
    let date: Date
    let configuration: TodayTasksWidgetConfigurationIntent
    let completedTasks: Set<String>

    func isComplete(_ task: String) -> Bool {
        completedTasks.contains(task.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
}

struct TodayTasksWidgetProvider: AppIntentTimelineProvider {
    private let store = WidgetInteractionStateStore()

    func placeholder(in context: Context) -> TodayTasksWidgetEntry {
        TodayTasksWidgetEntry(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            configuration: TodayTasksWidgetConfigurationIntent(),
            completedTasks: ["finish one open loop"]
        )
    }

    func snapshot(
        for configuration: TodayTasksWidgetConfigurationIntent,
        in context: Context
    ) async -> TodayTasksWidgetEntry {
        makeEntry(configuration: configuration, date: .now, preview: context.isPreview)
    }

    func timeline(
        for configuration: TodayTasksWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<TodayTasksWidgetEntry> {
        let now = Date.now
        return Timeline(
            entries: [makeEntry(configuration: configuration, date: now, preview: false)],
            policy: .after(WidgetInteractionStateStore.nextMidnight(after: now))
        )
    }

    private func makeEntry(
        configuration: TodayTasksWidgetConfigurationIntent,
        date: Date,
        preview: Bool
    ) -> TodayTasksWidgetEntry {
        let completed = Set(configuration.tasks.compactMap { task in
            (preview ? task == configuration.secondTask : store.isTaskComplete(task, on: date))
                ? task.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                : nil
        })
        return TodayTasksWidgetEntry(date: date, configuration: configuration, completedTasks: completed)
    }
}

struct TodayTasksWidgetView: View {
    let entry: TodayTasksWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label("Today", systemImage: "checklist")
                    .font(.headline)
                Spacer()
                Text("\(entry.completedTasks.count)/\(entry.configuration.tasks.count)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            ForEach(entry.configuration.tasks, id: \.self) { task in
                Button(intent: ToggleTodayTaskIntent(task: task)) {
                    HStack(spacing: 7) {
                        Image(systemName: entry.isComplete(task) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(entry.isComplete(task) ? Color.green : Color.secondary)
                        Text(task)
                            .strikethrough(entry.isComplete(task))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .font(.caption.weight(.medium))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(entry.isComplete(task) ? "Completed" : "Incomplete"), \(task)")
                .accessibilityHint("Toggles this task")
            }

            Spacer(minLength: 0)
        }
        .containerBackground(for: .widget) { Color(.secondarySystemBackground) }
    }
}

struct StandbyDeskDashboardTodayTasksWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.todayTasks,
            intent: TodayTasksWidgetConfigurationIntent.self,
            provider: TodayTasksWidgetProvider()
        ) { entry in
            TodayTasksWidgetView(entry: entry)
        }
        .configurationDisplayName("Today Tasks")
        .description("Keep three priorities visible and check them off without opening the app.")
        .supportedFamilies([.systemSmall])
    }
}
