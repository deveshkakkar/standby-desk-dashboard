import Foundation

enum IntegrationAuthorizationState: Equatable, Sendable {
    case unavailable
    case notDetermined
    case authorized
    case denied
    case restricted
}

struct DeskReminderItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let dueDate: Date?
    let priority: Int
}

enum DeskReminderOrdering {
    static func ordered(_ reminders: [DeskReminderItem], limit: Int = 5) -> [DeskReminderItem] {
        Array(reminders.sorted { lhs, rhs in
            switch (lhs.dueDate, rhs.dueDate) {
            case let (.some(left), .some(right)) where left != right:
                return left < right
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
        }.prefix(max(0, limit)))
    }
}

struct DeskWeatherSummary: Equatable, Sendable {
    let locationName: String
    let temperatureCelsius: Double
    let condition: String
    let symbolName: String
    let hourly: [DeskWeatherHour]
    var updatedAt: Date? = nil

    var isStale: Bool { isStale(at: .now) }

    func isStale(at date: Date) -> Bool {
        guard let updatedAt else { return true }
        let age = date.timeIntervalSince(updatedAt)
        return age < 0 || age > 3_600
    }

    var activitySummary: String {
        isStale ? "Weather needs refresh" : "Saved: \(conciseDescription)"
    }

    var conciseDescription: String {
        "\(temperatureCelsius.formatted(.number.precision(.fractionLength(0))))° · \(condition)"
    }
}

enum IntegrationUserMessage {
    static func reminders(for error: Error) -> String {
        "Reminders could not be loaded. Check access and try again."
    }

    static func health(for error: Error) -> String {
        "Health could not be updated. Check Health access and try again."
    }

    static func weather(for error: Error) -> String {
        "Weather could not be refreshed. Check location access and your connection."
    }

    static func liveActivity(for error: Error) -> String {
        "Desk Session could not start. Make sure Live Activities are enabled."
    }
}
