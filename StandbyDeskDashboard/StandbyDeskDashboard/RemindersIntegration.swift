@preconcurrency import EventKit
import Foundation

enum ReminderFetchBridge {
    @MainActor
    static func wait(
        _ start: (@escaping @Sendable ([DeskReminderItem]) -> Void) -> Void
    ) async -> [DeskReminderItem] {
        await withCheckedContinuation { continuation in
            let completion: @Sendable ([DeskReminderItem]) -> Void = { items in
                continuation.resume(returning: items)
            }
            start(completion)
        }
    }
}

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
        let reminders = await ReminderFetchBridge.wait { completion in
            let eventKitCompletion: @Sendable ([EKReminder]?) -> Void = { reminders in
                completion((reminders ?? []).map(Self.makeItem))
            }
            eventStore.fetchReminders(matching: predicate, completion: eventKitCompletion)
        }
        return DeskReminderOrdering.ordered(reminders)
    }

    nonisolated private static func makeItem(_ reminder: EKReminder) -> DeskReminderItem {
        DeskReminderItem(
            id: reminder.calendarItemIdentifier,
            title: reminder.title,
            dueDate: reminder.dueDateComponents.flatMap(Calendar.autoupdatingCurrent.date),
            priority: reminder.priority
        )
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
