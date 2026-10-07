import Foundation
import SwiftData
import Testing
@testable import StandbyDeskDashboard

struct DashboardExpansionTests {
    @Test
    func approvedTemplatesCreateOrdinaryDashboards() {
        let dashboards = DashboardTemplateKind.templates.map { template in
            DashboardFactory().make(template: template, existingDashboards: [])
        }

        #expect(dashboards.map(\.name) == [
            "Deep Work",
            "Daily Plan",
            "Meeting Mode",
            "Personal Overview"
        ])
        #expect(dashboards.map(\.templateKind) == DashboardTemplateKind.templates)
    }

    @Test
    func duplicateHasIndependentIdentityAndCopiedConfiguration() throws {
        let original = Dashboard(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Deep Work",
            isPinned: true,
            templateKind: .deepWork,
            timeZoneIdentifier: "UTC"
        )

        let duplicate = DashboardFactory().duplicate(original)
        let duplicateID = try #require(duplicate.id)
        let originalID = try #require(original.id)

        #expect(duplicateID != originalID)
        #expect(duplicate.name == "Deep Work Copy")
        #expect(duplicate.templateKind == .deepWork)
        #expect(duplicate.clockTimeZone == .utc)
        #expect(!duplicate.pinned)
    }

    @Test
    func pinnedDashboardsSortBeforeNewerUnpinnedDashboards() {
        let pinned = Dashboard(
            name: "Pinned",
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            isPinned: true
        )
        let newer = Dashboard(
            name: "Newer",
            createdAt: Date(timeIntervalSince1970: 1_700_000_100)
        )

        #expect(DashboardOrdering.pinnedFirst([newer, pinned]).map(\.name) == ["Pinned", "Newer"])
    }

    @Test
    func renamePinAndTimeZonePersist() throws {
        let container = try ModelContainer(
            for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let dashboard = Dashboard(name: "Original")
        context.insert(dashboard)
        try context.save()

        dashboard.name = "Studio"
        dashboard.isPinned = true
        dashboard.timeZoneIdentifier = "UTC"
        try context.save()

        let fetched = try #require(context.fetch(FetchDescriptor<Dashboard>()).first)
        #expect(fetched.name == "Studio")
        #expect(fetched.pinned)
        #expect(fetched.clockTimeZone == .utc)
    }
}
