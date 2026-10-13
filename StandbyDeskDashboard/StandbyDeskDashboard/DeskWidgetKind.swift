import Foundation

enum DeskWidgetKind: String, CaseIterable, Identifiable {
    case pomodoro
    case countdown
    case habit
    case deskNote
    case quickCounter
    case lastDone
    case routineChecklist
    case deskLauncher
    case waterGoal
    case medicationCheck
    case quickExpense

    var id: Self { self }

    var title: String {
        switch self {
        case .pomodoro: "Pomodoro"
        case .countdown: "Countdown"
        case .habit: "Habit Check-in"
        case .deskNote: "Desk Note"
        case .quickCounter: "Quick Counter"
        case .lastDone: "Last Done"
        case .routineChecklist: "Routine Checklist"
        case .deskLauncher: "Desk Launcher"
        case .waterGoal: "Water Goal"
        case .medicationCheck: "Medication Check"
        case .quickExpense: "Quick Expense"
        }
    }

    var summary: String {
        switch self {
        case .pomodoro: "Start, pause, resume, and reset a focus session."
        case .countdown: "Track a deadline, trip, launch, or milestone."
        case .habit: "Complete one daily habit and maintain its streak."
        case .deskNote: "Pin a short instruction, reminder, or reference."
        case .quickCounter: "Log water, reps, calls, or any repeated count."
        case .lastDone: "See when an irregular task was last completed."
        case .routineChecklist: "Run a recurring morning, shutdown, or travel checklist."
        case .deskLauncher: "Open four configurable apps, URLs, or shortcuts."
        case .waterGoal: "Log a daily water total."
        case .medicationCheck: "Record a daily medication check-in."
        case .quickExpense: "Log preset expenses against a monthly budget."
        }
    }

    var systemImage: String {
        switch self {
        case .pomodoro: "timer"
        case .countdown: "hourglass"
        case .habit: "flame"
        case .deskNote: "note.text"
        case .quickCounter: "plus.forwardslash.minus"
        case .lastDone: "checkmark.seal"
        case .routineChecklist: "list.bullet.clipboard"
        case .deskLauncher: "arrow.up.forward.app"
        case .waterGoal: "drop"
        case .medicationCheck: "pills"
        case .quickExpense: "dollarsign.circle"
        }
    }
}
