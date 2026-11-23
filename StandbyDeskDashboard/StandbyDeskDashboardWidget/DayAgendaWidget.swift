import AppIntents
import EventKit
import SwiftUI
import WidgetKit

private struct AgendaBox<Content: View>: View {
  let title: String
  let icon: String
  @ViewBuilder let content: Content
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label(title, systemImage: icon).font(.headline)
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .foregroundStyle(.white)
    .containerBackground(for: .widget) {
      LinearGradient(colors: [.indigo, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
  }
}

struct DayAgendaConfiguration: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Day Agenda"
  @Parameter(title: "Include all-day events", default: true) var includeAllDay: Bool
  init() { includeAllDay = true }
}
struct DayAgendaEntry: TimelineEntry {
  let date: Date
  let events: [AgendaEvent]
  let access: EKAuthorizationStatus
}
struct DayAgendaProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> DayAgendaEntry {
    DayAgendaEntry(
      date: .now,
      events: [
        AgendaEvent(
          title: "Team check-in", startDate: .now.addingTimeInterval(3_600), isAllDay: false)
      ], access: .fullAccess)
  }
  func snapshot(for configuration: DayAgendaConfiguration, in context: Context) async
    -> DayAgendaEntry
  {
    if context.isPreview { return placeholder(in: context) }
    return await timeline(for: configuration, in: context).entries.first ?? placeholder(in: context)
  }
  func timeline(for configuration: DayAgendaConfiguration, in context: Context) async -> Timeline<
    DayAgendaEntry
  > {
    let now = Date.now
    let status = EKEventStore.authorizationStatus(for: .event)
    var events: [AgendaEvent] = []
    if status == .fullAccess {
      let store = EKEventStore()
      let end = now.addingTimeInterval(172_800)
      events = store.events(
        matching: store.predicateForEvents(withStart: now, end: end, calendars: nil)
      ).map {
        AgendaEvent(
          title: $0.title ?? "Untitled", startDate: $0.startDate, endDate: $0.endDate,
          isAllDay: $0.isAllDay, isCancelled: $0.status == .canceled)
      }
    }
    let entry = DayAgendaEntry(
      date: now,
      events: AgendaHelper.upcoming(events, now: now, includeAllDay: configuration.includeAllDay),
      access: status)
    return Timeline(entries: [entry], policy: .after(AgendaHelper.nextRefresh(events, now: now)))
  }
}
struct DayAgendaView: View {
  let entry: DayAgendaEntry
  var body: some View {
    AgendaBox(title: "Day Agenda", icon: "calendar.badge.clock") {
      if entry.access != .fullAccess {
        Link(destination: URL(string: "standbydesk://diagnostics/calendar")!) {
          Label("Calendar unavailable — open diagnostics", systemImage: "exclamationmark.triangle")
            .font(.caption)
        }
      } else if entry.events.isEmpty {
        Text("No upcoming events").font(.title3.weight(.semibold))
      } else {
        ForEach(Array(entry.events.enumerated()), id: \.offset) { _, event in
          VStack(alignment: .leading) {
            Text(event.title).lineLimit(1)
            Text(
              event.isAllDay
                ? "All day" : event.startDate.formatted(date: .omitted, time: .shortened)
            ).font(.caption)
          }
        }
      }
    }.widgetURL(URL(string: "standbydesk://diagnostics/calendar"))
  }
}
struct StandbyDeskDashboardDayAgendaWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: WidgetIdentifiers.dayAgenda, intent: DayAgendaConfiguration.self,
      provider: DayAgendaProvider()
    ) { DayAgendaView(entry: $0) }.configurationDisplayName("Day Agenda").description(
      "Show the next three calendar events."
    ).supportedFamilies([.systemSmall])
  }
}
