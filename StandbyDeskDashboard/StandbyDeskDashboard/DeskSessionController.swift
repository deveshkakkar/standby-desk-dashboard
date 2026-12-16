import ActivityKit
import Foundation

@MainActor
protocol DeskSessionControlling {
    var isActive: Bool { get }
    func start(
        title: String,
        duration: TimeInterval,
        weatherSummary: String,
        nextReminderTitle: String,
        waterSummary: String
    ) async throws
    func end() async
}

@MainActor
struct LiveDeskSessionController: DeskSessionControlling {
    var isActive: Bool {
        Activity<DeskSessionAttributes>.activities.contains {
            $0.activityState == .active
                && DeskSessionLifecycle.isCurrent(endsAt: $0.content.state.endsAt)
        }
    }

    func start(
        title: String,
        duration: TimeInterval,
        weatherSummary: String,
        nextReminderTitle: String,
        waterSummary: String
    ) async throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw DeskSessionControllerError.activitiesDisabled
        }
        let now = Date.now
        for activity in Activity<DeskSessionAttributes>.activities
        where !DeskSessionLifecycle.isCurrent(endsAt: activity.content.state.endsAt, at: now)
            || activity.activityState != .active {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        guard !isActive else {
            throw DeskSessionControllerError.alreadyActive
        }

        let lifetime = DeskSessionDuration.clamped(duration)
        let attributes = DeskSessionAttributes(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Desk Session"
                : title,
            startedAt: now
        )
        let state = DeskSessionAttributes.ContentState(
            endsAt: now.addingTimeInterval(lifetime),
            weatherSummary: weatherSummary,
            nextReminderTitle: nextReminderTitle,
            waterSummary: waterSummary
        )
        let activity = try Activity.request(
            attributes: attributes,
            content: ActivityContent(
                state: state,
                staleDate: state.endsAt,
                relevanceScore: 100
            ),
            pushType: nil
        )
        let activityID = activity.id
        Task {
            try? await Task.sleep(for: .seconds(lifetime))
            guard !Task.isCancelled else { return }
            await Self.endActivity(id: activityID)
        }
    }

    private nonisolated static func endActivity(id: String) async {
        for activity in Activity<DeskSessionAttributes>.activities where activity.id == id {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func end() async {
        for activity in Activity<DeskSessionAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

enum DeskSessionControllerError: Error {
    case activitiesDisabled
    case alreadyActive
}
