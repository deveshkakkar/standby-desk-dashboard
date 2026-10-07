import Foundation
import Testing
@testable import StandbyDeskDashboard

struct WidgetDateCalculationsTests {
    @Test
    func monthGridUsesCalendarFirstWeekdayAndAlwaysReturnsSixWeeks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        calendar.firstWeekday = 1
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7)))

        let grid = WidgetDateCalculations.monthGrid(containing: date, calendar: calendar)

        #expect(grid.count == 42)
        #expect(grid.prefix(4).allSatisfy { $0 == nil })
        #expect(grid[4] == 1)
        #expect(grid.compactMap { $0 }.last == 31)
    }

    @Test(arguments: [
        WidgetProgressPeriod.day,
        .week,
        .month,
        .year
    ])
    func progressRemainsWithinValidBounds(period: WidgetProgressPeriod) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 12)))

        let value = WidgetDateCalculations.progress(through: date, period: period, calendar: calendar)

        #expect((0...1).contains(value.fraction))
        #expect((0...100).contains(value.percentage))
    }

    @Test
    func focusPromptIsStableForSameDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let morning = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 8)))
        let evening = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 7, hour: 20)))

        #expect(
            WidgetDateCalculations.focusPrompt(for: morning, calendar: calendar)
                == WidgetDateCalculations.focusPrompt(for: evening, calendar: calendar)
        )
    }
}
