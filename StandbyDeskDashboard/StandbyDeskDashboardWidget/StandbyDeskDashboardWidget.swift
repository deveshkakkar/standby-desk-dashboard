import AppIntents
import SwiftUI
import WidgetKit

enum ClockTimeZoneOption: String, AppEnum {
    case dashboard
    case utc

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Time Zone"
    static let caseDisplayRepresentations: [ClockTimeZoneOption: DisplayRepresentation] = [
        .dashboard: "Dashboard Time Zone",
        .utc: "UTC"
    ]
}

struct ClockDashboardEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Dashboard"
    static let defaultQuery = ClockDashboardQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct ClockDashboardQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [ClockDashboardEntity] {
        ClockWidgetSnapshotStore.appGroup().availableDashboards()
            .filter { identifiers.contains($0.id) }
            .map { ClockDashboardEntity(reference: $0) }
    }

    func suggestedEntities() async throws -> [ClockDashboardEntity] {
        ClockWidgetSnapshotStore.appGroup().availableDashboards()
            .map { ClockDashboardEntity(reference: $0) }
    }

    func defaultResult() async -> ClockDashboardEntity? {
        ClockWidgetSnapshotStore.appGroup().availableDashboards()
            .max { $0.publishedAt < $1.publishedAt }
            .map { ClockDashboardEntity(reference: $0) }
    }
}

private extension ClockDashboardEntity {
    init(reference: ClockWidgetDashboardReference) {
        id = reference.id
        name = reference.name
    }
}

struct ClockWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Clock Configuration"
    static let description = IntentDescription("Choose how the clock is displayed.")

    @Parameter(title: "Dashboard")
    var dashboard: ClockDashboardEntity?

    @Parameter(title: "Time Zone", default: .dashboard)
    var timeZone: ClockTimeZoneOption

    @Parameter(title: "Show Dashboard Name", default: true)
    var showsDashboardName: Bool

    init() {
        dashboard = nil
        timeZone = .dashboard
        showsDashboardName = true
    }

    init(
        dashboard: ClockDashboardEntity? = nil,
        timeZone: ClockTimeZoneOption,
        showsDashboardName: Bool = true
    ) {
        self.dashboard = dashboard
        self.timeZone = timeZone
        self.showsDashboardName = showsDashboardName
    }
}

struct ClockWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ClockWidgetSnapshot
    let configuration: ClockWidgetConfigurationIntent
    let usesFallback: Bool

    var timeZone: TimeZone {
        switch configuration.timeZone {
        case .dashboard:
            TimeZone(identifier: snapshot.timeZoneIdentifier) ?? .autoupdatingCurrent
        case .utc:
            TimeZone(secondsFromGMT: 0) ?? .gmt
        }
    }
}

struct ClockWidgetProvider: AppIntentTimelineProvider {
    private let snapshotStore = ClockWidgetSnapshotStore.appGroup()

    func placeholder(in context: Context) -> ClockWidgetEntry {
        ClockWidgetEntry(
            date: Date(timeIntervalSince1970: 1_700_000_000),
            snapshot: .fallback,
            configuration: ClockWidgetConfigurationIntent(),
            usesFallback: true
        )
    }

    func snapshot(
        for configuration: ClockWidgetConfigurationIntent,
        in context: Context
    ) async -> ClockWidgetEntry {
        makeEntry(
            date: .now,
            configuration: configuration,
            resolvedSnapshot: loadSnapshot(for: configuration)
        )
    }

    func timeline(
        for configuration: ClockWidgetConfigurationIntent,
        in context: Context
    ) async -> Timeline<ClockWidgetEntry> {
        let start = Date.now
        let resolvedSnapshot = loadSnapshot(for: configuration)
        let entries = ClockWidgetTimelineSchedule.minuteEntries(startingAt: start).map { date in
            makeEntry(
                date: date,
                configuration: configuration,
                resolvedSnapshot: resolvedSnapshot
            )
        }

        return Timeline(entries: entries, policy: .atEnd)
    }

    func recommendations() -> [AppIntentRecommendation<ClockWidgetConfigurationIntent>] {
        let recommendations = snapshotStore.availableDashboards().map { reference in
            AppIntentRecommendation(
                intent: ClockWidgetConfigurationIntent(
                    dashboard: ClockDashboardEntity(reference: reference),
                    timeZone: .dashboard
                ),
                description: reference.name
            )
        }

        guard !recommendations.isEmpty else {
            return [
                AppIntentRecommendation(
                    intent: ClockWidgetConfigurationIntent(timeZone: .dashboard),
                    description: "Dashboard Time Zone"
                )
            ]
        }

        return recommendations
    }

    private func makeEntry(
        date: Date,
        configuration: ClockWidgetConfigurationIntent,
        resolvedSnapshot: (snapshot: ClockWidgetSnapshot, usesFallback: Bool)
    ) -> ClockWidgetEntry {
        ClockWidgetEntry(
            date: date,
            snapshot: resolvedSnapshot.snapshot,
            configuration: configuration,
            usesFallback: resolvedSnapshot.usesFallback
        )
    }

    private func loadSnapshot(
        for configuration: ClockWidgetConfigurationIntent
    ) -> (snapshot: ClockWidgetSnapshot, usesFallback: Bool) {
        let result: ClockWidgetSnapshotLoadResult
        if let dashboardID = configuration.dashboard?.id {
            result = snapshotStore.load(dashboardID: dashboardID)
        } else {
            result = snapshotStore.load()
        }

        switch result {
        case .snapshot(let snapshot):
            return (snapshot, false)
        case .missing, .corrupt, .unsupportedVersion:
            return (.fallback, true)
        }
    }
}

struct ClockWidgetView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let entry: ClockWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "clock")
                    .accessibilityHidden(true)

                Spacer()

                if entry.usesFallback {
                    Image(systemName: "iphone.and.arrow.forward")
                        .accessibilityLabel("Open the app to update this widget")
                }
            }
            .font(.headline)

            Spacer(minLength: 4)

            Text(entry.date, format: timeFormatStyle)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .contentTransition(isLuminanceReduced ? .identity : .numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(entry.date, format: dateFormatStyle)
                .font(.caption)
                .foregroundStyle(.white)
                .lineLimit(1)

            if entry.configuration.showsDashboardName {
                Text(entry.snapshot.dashboardName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .privacySensitive()
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetAccentable()
        .accessibilityElement(children: .combine)
        .containerBackground(for: .widget) {
            if isLuminanceReduced {
                Color.black
            } else {
                LinearGradient(
                    colors: [.indigo, .blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var timeFormatStyle: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime.hour().minute()
        style.timeZone = entry.timeZone
        return style
    }

    private var dateFormatStyle: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime
            .weekday(.abbreviated)
            .month(.abbreviated)
            .day()
        style.timeZone = entry.timeZone
        return style
    }
}

struct StandbyDeskDashboardClockWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: WidgetIdentifiers.clock,
            intent: ClockWidgetConfigurationIntent.self,
            provider: ClockWidgetProvider()
        ) { entry in
            ClockWidgetView(entry: entry)
        }
        .configurationDisplayName("Desk Clock")
        .description("Show a focused clock from your desk dashboard.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct StandbyDeskDashboardWidgetBundle: WidgetBundle {
    var body: some Widget {
        StandbyDeskDashboardClockWidget()
        StandbyDeskDashboardPomodoroWidget()
        StandbyDeskDashboardCountdownWidget()
        StandbyDeskDashboardTodayTasksWidget()
        StandbyDeskDashboardHabitWidget()
        StandbyDeskDashboardDeskNoteWidget()
        StandbyDeskDashboardNextEventWidget()
        StandbyDeskDashboardQuickCounterWidget()
        StandbyDeskDashboardLastDoneWidget()
        StandbyDeskDashboardRoutineChecklistWidget()
        StandbyDeskDashboardDeskLauncherWidget()
        StandbyDeskDashboardDayAgendaWidget()
        StandbyDeskDashboardWaterGoalWidget()
        StandbyDeskDashboardMedicationCheckWidget()
        StandbyDeskDashboardQuickExpenseWidget()
        StandbyDeskDashboardDualWorldClockWidget()
        StandbyDeskDashboardWeatherWidget()
        DeskSessionLiveActivity()
    }
}

struct ClockWidgetView_Previews: PreviewProvider {
    static var previews: some View {
        ClockWidgetView(
            entry: ClockWidgetEntry(
                date: Date(timeIntervalSince1970: 1_700_000_000),
                snapshot: .fallback,
                configuration: ClockWidgetConfigurationIntent(),
                usesFallback: false
            )
        )
        .previewContext(WidgetPreviewContext(family: .systemSmall))
    }
}
