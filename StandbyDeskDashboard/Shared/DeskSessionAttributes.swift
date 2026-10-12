import ActivityKit
import Foundation

struct DeskSessionAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let endsAt: Date
        let weatherSummary: String
        let nextReminderTitle: String
        let waterSummary: String
    }

    let title: String
    let startedAt: Date
}

enum DeskSessionDuration {
    static let minimum: TimeInterval = 60 * 60
    static let maximum: TimeInterval = 8 * 60 * 60

    static func clamped(_ seconds: TimeInterval) -> TimeInterval {
        min(max(seconds, minimum), maximum)
    }
}

enum DeskSessionLifecycle {
    static func isCurrent(endsAt: Date, at date: Date = .now) -> Bool {
        endsAt > date
    }
}
