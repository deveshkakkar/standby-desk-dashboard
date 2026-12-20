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
    var screenStyleRawValue: String?
    var screenThemeRawValue: String?
    var screenTimeFormatRawValue: String?
    var screenShowsSeconds: Bool?
    var screenShowsDate: Bool?
    var screenShowsCaption: Bool?
    var screenAdjacentMinutes: Bool?
    var screenCaption: String?
    var screenBurnInProtectionEnabled: Bool?
    var screenDimLevel: Double?
    var widehourLook: String?
    var widehourSceneID: String?
    var widehourDetail: String?

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        isPinned: Bool = false,
        templateKind: DashboardTemplateKind = .custom,
        timeZoneIdentifier: String? = nil,
        screenStyle: DeskScreenStyle = .flipClock,
        screenTheme: DeskScreenTheme = .midnight,
        screenTimeFormat: DeskScreenTimeFormat = .system,
        screenShowsSeconds: Bool = true,
        screenShowsDate: Bool = true,
        screenCaption: String? = nil,
        screenBurnInProtectionEnabled: Bool = true,
        screenDimLevel: Double = 0,
        screenShowsCaption: Bool = true,
        screenAdjacentMinutes: Bool = false, widehourLook: String? = nil, widehourDetail: String? = nil,
        widehourSceneID: String? = nil
    ) {
        self.widehourLook = widehourLook
        self.widehourSceneID = widehourSceneID
        self.widehourDetail = widehourDetail
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.isPinned = isPinned
        templateKindRawValue = templateKind.rawValue
        self.timeZoneIdentifier = timeZoneIdentifier
        screenStyleRawValue = screenStyle.rawValue
        screenThemeRawValue = screenTheme.rawValue
        screenTimeFormatRawValue = screenTimeFormat.rawValue
        self.screenShowsSeconds = screenShowsSeconds
        self.screenShowsDate = screenShowsDate
        self.screenCaption = screenCaption
        self.screenShowsCaption = screenShowsCaption
        self.screenAdjacentMinutes = screenAdjacentMinutes
        self.screenBurnInProtectionEnabled = screenBurnInProtectionEnabled
        self.screenDimLevel = min(max(screenDimLevel, 0), 0.75)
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

    var screenStyle: DeskScreenStyle {
        DeskScreenStyle(rawValue: screenStyleRawValue ?? "") ?? .flipClock
    }

    var screenTheme: DeskScreenTheme {
        DeskScreenTheme(rawValue: screenThemeRawValue ?? "") ?? .midnight
    }

    var screenTimeFormat: DeskScreenTimeFormat {
        DeskScreenTimeFormat(rawValue: screenTimeFormatRawValue ?? "") ?? .system
    }

    var showsSeconds: Bool {
        screenShowsSeconds ?? true
    }

    var showsDate: Bool {
        screenShowsDate ?? true
    }

    var showsCaption: Bool { screenShowsCaption ?? true }
    var adjacentMinutes: Bool { screenAdjacentMinutes ?? false }

    var screenCaptionText: String {
        let value = screenCaption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value
    }

    var burnInProtectionEnabled: Bool {
        screenBurnInProtectionEnabled ?? true
    }

    var dimLevel: Double {
        min(max(screenDimLevel ?? 0, 0), 0.75)
    }
}
