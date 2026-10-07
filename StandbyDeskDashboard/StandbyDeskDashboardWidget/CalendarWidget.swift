import SwiftUI
import WidgetKit

struct CalendarWidgetEntry: TimelineEntry {
    let date: Date
}

struct CalendarWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> CalendarWidgetEntry {
        CalendarWidgetEntry(date: Date(timeIntervalSince1970: 1_700_000_000))
    }

    func getSnapshot(in context: Context, completion: @escaping (CalendarWidgetEntry) -> Void) {
        completion(CalendarWidgetEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarWidgetEntry>) -> Void) {
        let now = Date.now
        completion(Timeline(
            entries: [CalendarWidgetEntry(date: now)],
            policy: .after(WidgetDateCalculations.nextMidnight(after: now))
        ))
    }
}

struct CalendarWidgetView: View {
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
    let entry: CalendarWidgetEntry

    private var calendar: Calendar { .autoupdatingCurrent }
    private var monthDays: [Int?] {
        WidgetDateCalculations.monthGrid(containing: entry.date, calendar: calendar)
    }

    var body: some View {
        VStack(spacing: 5) {
            HStack {
                Text(entry.date, format: .dateTime.month(.wide))
                    .font(.headline)
                Spacer()
                Text(entry.date, format: .dateTime.year())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                ForEach(Array(monthDays.enumerated()), id: \.offset) { _, day in
                    if let day {
                        Text("\(day)")
                            .font(.system(size: 9, weight: isToday(day) ? .bold : .regular))
                            .frame(maxWidth: .infinity, minHeight: 12)
                            .background(isToday(day) ? Color.accentColor : .clear, in: Circle())
                            .foregroundStyle(isToday(day) ? Color.white : Color.primary)
                    } else {
                        Color.clear.frame(height: 12)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.date.formatted(.dateTime.month(.wide).year()))
        .accessibilityValue("Today is \(entry.date.formatted(.dateTime.weekday(.wide).month().day()))")
        .containerBackground(for: .widget) { Color(.systemBackground) }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let split = calendar.firstWeekday - 1
        return Array(symbols[split...] + symbols[..<split])
    }

    private func isToday(_ day: Int) -> Bool {
        calendar.component(.day, from: entry.date) == day
    }
}

struct StandbyDeskDashboardCalendarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetIdentifiers.calendar, provider: CalendarWidgetProvider()) { entry in
            CalendarWidgetView(entry: entry)
        }
        .configurationDisplayName("Month Calendar")
        .description("See the current month and today's date at a glance.")
        .supportedFamilies([.systemSmall])
    }
}
