import Foundation
import Testing
@testable import StandbyDeskDashboard

struct StandbyDeskDashboardTests {
    @Test
    func dashboardUsesProvidedValues() {
        let creationDate = Date(timeIntervalSince1970: 1_700_000_000)
        let dashboard = Dashboard(name: "Deep Work", createdAt: creationDate)

        #expect(dashboard.name == "Deep Work")
        #expect(dashboard.createdAt == creationDate)
    }
}

