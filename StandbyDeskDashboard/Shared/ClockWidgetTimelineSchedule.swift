import Foundation

enum ClockWidgetTimelineSchedule {
    static func minuteEntries(
        startingAt date: Date,
        count: Int = 61,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [Date] {
        guard count > 0,
              let minuteStart = calendar.dateInterval(of: .minute, for: date)?.start else {
            return []
        }

        return (0..<count).compactMap { minuteOffset in
            calendar.date(byAdding: .minute, value: minuteOffset, to: minuteStart)
        }
    }
}
