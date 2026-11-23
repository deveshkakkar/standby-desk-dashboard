import AppIntents
import EventKit
import SwiftUI
import WidgetKit

struct NextEventWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Next Event Configuration"
    static let description = IntentDescription("Show the next non-all-day calendar event.")

    init() {}
}

struct NextEventWidgetEntry: TimelineEntry {
    let date: Date
    let title: String?
    let startDate: Date?
    let location: String?
    let url: URL?
    let access: EKAuthorizationStatus
}

struct NextEventWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> NextEventWidgetEntry {
        NextEventWidgetEntry(date: .now, title: "Team check-in", startDate: .now.addingTimeInterval(3_600), location: "Desk", url: nil, access: .fullAccess)
    }

    func snapshot(for configuration: NextEventWidgetConfigurationIntent, in context: Context) async -> NextEventWidgetEntry {
        makeEntry(date: .now, preview: context.isPreview)
    }

    func timeline(for configuration: NextEventWidgetConfigurationIntent, in context: Context) async -> Timeline<NextEventWidgetEntry> {
        let now = Date.now
        let entry = makeEntry(date: now, preview: false)
        let coarseRefresh = now.addingTimeInterval(1_800)
        let refresh = entry.startDate.map { max(now.addingTimeInterval(60), min(coarseRefresh, $0)) } ?? coarseRefresh
        return Timeline(entries: [entry], policy: .after(refresh))
    }

    private func makeEntry(date: Date, preview: Bool) -> NextEventWidgetEntry {
        let status = EKEventStore.authorizationStatus(for: .event)
        guard !preview, status == .fullAccess else {
            return NextEventWidgetEntry(date: date, title: preview ? "Next event" : nil, startDate: preview ? date.addingTimeInterval(3_600) : nil, location: nil, url: nil, access: status)
        }
        let store = EKEventStore()
        let end = Calendar.autoupdatingCurrent.date(byAdding: .hour, value: 24, to: date) ?? date.addingTimeInterval(86_400)
        let events = store.events(matching: store.predicateForEvents(withStart: date, end: end, calendars: nil))
            .filter { !$0.isAllDay && $0.status != .canceled && $0.startDate >= date }
            .sorted { $0.startDate < $1.startDate }
        guard let event = events.first else { return NextEventWidgetEntry(date: date, title: nil, startDate: nil, location: nil, url: nil, access: status) }
        return NextEventWidgetEntry(date: date, title: event.title, startDate: event.startDate, location: event.location, url: event.url, access: status)
    }
}

struct NextEventWidgetView: View {
    let entry: NextEventWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label("Next event", systemImage: "calendar")
                .font(.headline)
            Spacer(minLength: 0)
            if let title = entry.title, let startDate = entry.startDate {
                Text(title).font(.system(.title3, design: .rounded, weight: .bold)).lineLimit(3).minimumScaleFactor(0.72)
                Text(startDate, format: .dateTime.weekday(.abbreviated).hour().minute()).font(.caption.weight(.semibold))
                if let location = entry.location, !location.isEmpty { Text(location).font(.caption).lineLimit(1) }
                if let url = entry.url { Link(destination: url) { Label("Open meeting", systemImage: "link") }.font(.caption) }
            } else {
                Text(emptyText).font(.system(.title3, design: .rounded, weight: .semibold)).lineLimit(4)
            }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) { LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing) }
        .accessibilityElement(children: .contain)
    }
    private var emptyText: String {
        switch entry.access { case .denied, .restricted, .writeOnly: "Allow Calendar access in the app"; case .notDetermined: "Open the app to enable Calendar"; default: "No upcoming event" }
    }
}

struct StandbyDeskDashboardNextEventWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetIdentifiers.nextEvent, intent: NextEventWidgetConfigurationIntent.self, provider: NextEventWidgetProvider()) { entry in NextEventWidgetView(entry: entry) }
            .configurationDisplayName("Next Event").description("Show the next calendar event without opening the app.").supportedFamilies([.systemSmall])
    }
}
