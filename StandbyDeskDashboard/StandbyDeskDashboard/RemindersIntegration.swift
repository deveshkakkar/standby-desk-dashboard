@preconcurrency import EventKit
import Foundation

@MainActor
protocol RemindersIntegrating {
    var authorizationState: IntegrationAuthorizationState { get }
    func requestAccess() async throws -> Bool
    func incompleteReminders() async throws -> [DeskReminderItem]
    func complete(id: String) throws
}

@MainActor
final class EventKitRemindersService: RemindersIntegrating {
    private let eventStore: EKEventStore

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    var authorizationState: IntegrationAuthorizationState {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess, .authorized:
            .authorized
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .restricted:
            .restricted
        case .writeOnly:
            .denied
        @unknown default:
            .unavailable
        }
    }

    func requestAccess() async throws -> Bool {
        try await eventStore.requestFullAccessToReminders()
    }

    func incompleteReminders() async throws -> [DeskReminderItem] {
        guard authorizationState == .authorized else { return [] }
        let predicate = eventStore.predicateForIncompleteReminders(
            withDueDateStarting: nil,
            ending: nil,
            calendars: nil
        )
        let reminders: [DeskReminderItem] = await withCheckedContinuation { continuation in
            eventStore.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: (reminders ?? []).map {
                    DeskReminderItem(
                        id: $0.calendarItemIdentifier,
                        title: $0.title,
                        dueDate: $0.dueDateComponents.flatMap(Calendar.autoupdatingCurrent.date),
                        priority: $0.priority
                    )
                })
            }
        }
        return DeskReminderOrdering.ordered(reminders)
    }

    func complete(id: String) throws {
        guard authorizationState == .authorized,
              let reminder = eventStore.calendarItem(withIdentifier: id) as? EKReminder
        else {
            throw RemindersIntegrationError.reminderUnavailable
        }
        reminder.isCompleted = true
        try eventStore.save(reminder, commit: true)
    }
}

enum RemindersIntegrationError: Error {
    case reminderUnavailable
}
