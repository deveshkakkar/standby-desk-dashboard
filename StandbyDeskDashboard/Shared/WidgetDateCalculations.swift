import Foundation

enum WidgetProgressPeriod: String, CaseIterable, Codable {
    case day
    case week
    case month
    case year
}

struct WidgetProgressValue: Equatable {
    let fraction: Double
    let percentage: Int
    let title: String
    let detail: String
}

enum WidgetDateCalculations {
    static let focusPrompts = [
        "Protect one meaningful hour.",
        "Finish the smallest useful thing.",
        "Make the next action obvious.",
        "Choose depth over noise.",
        "Leave one thing better.",
        "Start before you feel ready.",
        "Close the loop you opened."
    ]

    static func monthGrid(
        containing date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [Int?] {
        guard let month = calendar.dateInterval(of: .month, for: date),
              let dayRange = calendar.range(of: .day, in: .month, for: date) else {
            return Array(repeating: nil, count: 42)
        }

        let weekday = calendar.component(.weekday, from: month.start)
        let leadingBlanks = (weekday - calendar.firstWeekday + 7) % 7
        var days = Array(repeating: Optional<Int>.none, count: leadingBlanks)
        days.append(contentsOf: dayRange.map(Optional.some))
        days.append(contentsOf: Array(repeating: nil, count: max(0, 42 - days.count)))
        return Array(days.prefix(42))
    }

    static func progress(
        through date: Date,
        period: WidgetProgressPeriod,
        calendar: Calendar = .autoupdatingCurrent
    ) -> WidgetProgressValue {
        let component: Calendar.Component
        switch period {
        case .day: component = .day
        case .week: component = .weekOfYear
        case .month: component = .month
        case .year: component = .year
        }

        guard let interval = calendar.dateInterval(of: component, for: date),
              interval.duration > 0 else {
            return WidgetProgressValue(
                fraction: 0,
                percentage: 0,
                title: period.rawValue.capitalized,
                detail: "Starting"
            )
        }

        let fraction = min(max(date.timeIntervalSince(interval.start) / interval.duration, 0), 1)
        let percentage = Int((fraction * 100).rounded())
        return WidgetProgressValue(
            fraction: fraction,
            percentage: percentage,
            title: period.rawValue.capitalized,
            detail: detail(for: period, date: date, calendar: calendar)
        )
    }

    static func focusPrompt(
        for date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> String {
        let day = max(calendar.ordinality(of: .day, in: .year, for: date) ?? 1, 1)
        return focusPrompts[(day - 1) % focusPrompts.count]
    }

    static func nextMidnight(
        after date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Date {
        calendar.nextDate(
            after: date,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) ?? date.addingTimeInterval(86_400)
    }

    private static func detail(
        for period: WidgetProgressPeriod,
        date: Date,
        calendar: Calendar
    ) -> String {
        switch period {
        case .day:
            return date.formatted(.dateTime.weekday(.wide))
        case .week:
            let week = calendar.component(.weekOfYear, from: date)
            return "Week \(week)"
        case .month:
            return date.formatted(.dateTime.month(.wide))
        case .year:
            return date.formatted(.dateTime.year())
        }
    }
}
