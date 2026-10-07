import Foundation
import Testing
@testable import StandbyDeskDashboard

struct StandbyDeskDashboardTests {
    @Test
    func dashboardUsesProvidedValues() {
        let identifier = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let creationDate = Date(timeIntervalSince1970: 1_700_000_000)
        let dashboard = Dashboard(id: identifier, name: "Deep Work", createdAt: creationDate)

        #expect(dashboard.id == identifier)
        #expect(dashboard.name == "Deep Work")
        #expect(dashboard.createdAt == creationDate)
    }
}
