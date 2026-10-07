import Foundation
import SwiftData
import Testing
@testable import StandbyDeskDashboard

struct DashboardIdentityRepairerTests {
    @Test
    func repairsDuplicateIdentifiersFromPreReleaseSchema() throws {
        let container = try ModelContainer(
            for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let duplicateID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        context.insert(Dashboard(id: duplicateID, name: "First"))
        context.insert(Dashboard(id: duplicateID, name: "Second"))
        try context.save()

        let repairedCount = try DashboardIdentityRepairer()
            .repairDuplicateIdentifiers(in: context)
        let dashboards = try context.fetch(FetchDescriptor<Dashboard>())

        #expect(repairedCount == 1)
        #expect(Set(dashboards.compactMap(\.id)).count == 2)
        #expect(dashboards.allSatisfy { $0.id != nil })
    }

    @Test
    func repairsMissingIdentifierFromPreReleaseSchema() throws {
        let container = try ModelContainer(
            for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let dashboard = Dashboard(name: "Legacy")
        dashboard.id = nil
        context.insert(dashboard)
        try context.save()

        let repairedCount = try DashboardIdentityRepairer()
            .repairDuplicateIdentifiers(in: context)

        #expect(repairedCount == 1)
        #expect(dashboard.id != nil)
    }

    @Test
    func leavesUniqueIdentifiersUnchanged() throws {
        let container = try ModelContainer(
            for: Dashboard.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        context.insert(Dashboard(name: "First"))
        context.insert(Dashboard(name: "Second"))
        try context.save()

        let repairedCount = try DashboardIdentityRepairer()
            .repairDuplicateIdentifiers(in: context)

        #expect(repairedCount == 0)
    }
}
