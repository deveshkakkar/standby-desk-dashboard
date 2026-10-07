import Foundation
import SwiftData

@Model
final class Dashboard {
    var id: UUID?
    var name: String
    var createdAt: Date
    var isPinned: Bool?
    var templateKindRawValue: String?
    var timeZoneIdentifier: String?

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        isPinned: Bool = false,
        templateKind: DashboardTemplateKind = .custom,
        timeZoneIdentifier: String? = nil
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.isPinned = isPinned
        templateKindRawValue = templateKind.rawValue
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    var pinned: Bool {
        isPinned ?? false
    }

    var templateKind: DashboardTemplateKind {
        DashboardTemplateKind(rawValue: templateKindRawValue ?? "") ?? .custom
    }

    var clockTimeZone: DashboardClockTimeZone {
        timeZoneIdentifier == "UTC" ? .utc : .local
    }
}
