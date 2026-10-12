import AppIntents
import SwiftUI
import WidgetKit

struct DualWorldClockConfiguration: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Dual World Clock"
  @Parameter(title: "First label", default: "San Francisco") var firstLabel: String
  @Parameter(title: "First IANA zone", default: "America/Los_Angeles") var firstZone: String
  @Parameter(title: "Second label", default: "London") var secondLabel: String
  @Parameter(title: "Second IANA zone", default: "Europe/London") var secondZone: String
  init() {
    firstLabel = "San Francisco"
    firstZone = "America/Los_Angeles"
    secondLabel = "London"
    secondZone = "Europe/London"
  }
}
struct DualWorldClockEntry: TimelineEntry {
  let date: Date
  let configuration: DualWorldClockConfiguration
}
struct DualWorldClockProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> DualWorldClockEntry {
    DualWorldClockEntry(date: .now, configuration: DualWorldClockConfiguration())
  }
  func snapshot(for configuration: DualWorldClockConfiguration, in context: Context) async
    -> DualWorldClockEntry
  { DualWorldClockEntry(date: .now, configuration: configuration) }
  func timeline(for configuration: DualWorldClockConfiguration, in context: Context) async
    -> Timeline<DualWorldClockEntry>
  {
    let date = Date.now
    return Timeline(
      entries: [DualWorldClockEntry(date: date, configuration: configuration)],
      policy: .after(DualWorldClockHelper.nextMinute(date)))
  }
}
struct DualWorldClockView: View {
  let entry: DualWorldClockEntry
  var body: some View {
    VStack(alignment: .leading, spacing: 7) {
      Label("Dual World Clock", systemImage: "globe").font(.headline)
      if let first = TimeZone(identifier: entry.configuration.firstZone),
        let second = TimeZone(identifier: entry.configuration.secondZone),
        !entry.configuration.firstLabel.isEmpty, !entry.configuration.secondLabel.isEmpty
      {
        clock(entry.configuration.firstLabel, first)
        clock(entry.configuration.secondLabel, second)
      } else {
        Label("Configure valid IANA zones", systemImage: "exclamationmark.triangle").font(.caption)
      }
    }.foregroundStyle(.white).containerBackground(for: .widget) {
      LinearGradient(
        colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
    }.accessibilityElement(children: .contain)
  }
  @ViewBuilder private func clock(_ label: String, _ zone: TimeZone) -> some View {
    let day = DualWorldClockHelper.isDay(entry.date, zone: zone)
    HStack {
      Text(label).lineLimit(1)
      Spacer(minLength: 2)
      Text(entry.date, format: timeStyle(zone)).monospacedDigit()
      Text(day ? "Day" : "Night").font(.caption2.bold()).accessibilityLabel(
        day ? "Daytime" : "Nighttime")
    }
  }
  private func timeStyle(_ zone: TimeZone) -> Date.FormatStyle {
    var style = Date.FormatStyle.dateTime.hour().minute()
    style.timeZone = zone
    return style
  }
}
struct StandbyDeskDashboardDualWorldClockWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: WidgetIdentifiers.dualWorldClock, intent: DualWorldClockConfiguration.self,
      provider: DualWorldClockProvider()
    ) { DualWorldClockView(entry: $0) }.configurationDisplayName("Dual World Clock").description(
      "Show two configured IANA time zones."
    ).supportedFamilies([.systemSmall])
  }
}
