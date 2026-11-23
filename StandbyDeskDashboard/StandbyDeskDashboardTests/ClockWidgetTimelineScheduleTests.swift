import Foundation
import Testing
@testable import StandbyDeskDashboard

struct ClockWidgetTimelineScheduleTests {
    @Test
    func entriesAlignToMinuteBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let start = Date(timeIntervalSince1970: 1_700_000_037)

        let entries = ClockWidgetTimelineSchedule.minuteEntries(
            startingAt: start,
            count: 3,
            calendar: calendar
        )

        #expect(entries.count == 3)
        #expect(calendar.component(.second, from: entries[0]) == 0)
        #expect(entries[0] <= start)
        #expect(entries[1].timeIntervalSince(entries[0]) == 60)
        #expect(entries[2].timeIntervalSince(entries[1]) == 60)
    }
}
