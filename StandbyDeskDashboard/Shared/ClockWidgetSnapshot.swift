import Foundation

struct ClockWidgetSnapshot: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    let schemaVersion: Int
    let dashboardID: UUID
    let dashboardName: String
    let timeZoneIdentifier: String
    let publishedAt: Date

    init(
        schemaVersion: Int = Self.currentSchemaVersion,
        dashboardID: UUID,
        dashboardName: String,
        timeZoneIdentifier: String,
        publishedAt: Date
    ) {
        self.schemaVersion = schemaVersion
        self.dashboardID = dashboardID
        self.dashboardName = dashboardName
        self.timeZoneIdentifier = timeZoneIdentifier
        self.publishedAt = publishedAt
    }

    static let fallback = ClockWidgetSnapshot(
        dashboardID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
        dashboardName: "Deep Work",
        timeZoneIdentifier: TimeZone.autoupdatingCurrent.identifier,
        publishedAt: Date(timeIntervalSince1970: 1_700_000_000)
    )
}
