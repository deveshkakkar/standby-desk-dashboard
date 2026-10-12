import SwiftUI
import WidgetKit

struct DeskWeatherEntry: TimelineEntry {
    let date: Date
    let snapshot: DeskWeatherSnapshot
    let isAvailable: Bool
    let isStale: Bool
}

struct DeskWeatherProvider: TimelineProvider {
    private let store = DeskWeatherSnapshotStore()

    func placeholder(in context: Context) -> DeskWeatherEntry {
        DeskWeatherEntry(date: .now, snapshot: .preview, isAvailable: true, isStale: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DeskWeatherEntry) -> Void) {
        completion(entry(at: .now, preview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DeskWeatherEntry>) -> Void) {
        let now = Date.now
        completion(
            Timeline(
                entries: [entry(at: now, preview: false)],
                policy: .after(now.addingTimeInterval(30 * 60))
            )
        )
    }

    private func entry(at date: Date, preview: Bool) -> DeskWeatherEntry {
        let storedSnapshot = store.load()
        let snapshot = preview ? DeskWeatherSnapshot.preview : storedSnapshot ?? .preview
        return DeskWeatherEntry(
            date: date,
            snapshot: snapshot,
            isAvailable: preview || storedSnapshot != nil,
            isStale: storedSnapshot.map { !$0.isFresh(at: date) } ?? false
        )
    }
}

struct DeskWeatherWidgetView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    let entry: DeskWeatherEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if entry.isAvailable {
                HStack {
                    Image(systemName: entry.snapshot.symbolName)
                        .font(.title2)
                    Spacer()
                    if entry.isStale {
                        Image(systemName: "arrow.clockwise")
                            .accessibilityLabel("Weather needs refresh")
                    }
                }
                Text("\(entry.snapshot.temperatureCelsius.formatted(.number.precision(.fractionLength(0))))°")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                Text(entry.snapshot.condition)
                    .font(.headline)
                    .lineLimit(1)
                Text(entry.snapshot.locationName)
                    .font(.caption)
                    .lineLimit(1)
            } else {
                Label("Weather", systemImage: "cloud.sun")
                    .font(.headline)
                Spacer()
                Text("Refresh weather in the app")
                    .font(.headline)
                    .multilineTextAlignment(.leading)
            }
        }
        .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.72 : 1))
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [.blue, .indigo],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .widgetURL(URL(string: "standbydesk://integrations/weather"))
    }
}

struct StandbyDeskDashboardWeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetIdentifiers.weather, provider: DeskWeatherProvider()) {
            DeskWeatherWidgetView(entry: $0)
        }
        .configurationDisplayName("Weather")
        .description("Show the latest WeatherKit snapshot refreshed from the app.")
        .supportedFamilies([.systemSmall])
    }
}
