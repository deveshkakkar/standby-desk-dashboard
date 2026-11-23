import Foundation
import SwiftData

struct DashboardIdentityRepairer {
    @discardableResult
    func repairDuplicateIdentifiers(in modelContext: ModelContext) throws -> Int {
        let dashboards = try modelContext.fetch(
            FetchDescriptor<Dashboard>(sortBy: [SortDescriptor(\.createdAt)])
        )
        var knownIdentifiers = Set<UUID>()
        var repairedCount = 0

        for dashboard in dashboards {
            if let identifier = dashboard.id,
               knownIdentifiers.insert(identifier).inserted {
                continue
            }

            var replacement = UUID()
            while knownIdentifiers.contains(replacement) {
                replacement = UUID()
            }

            dashboard.id = replacement
            knownIdentifiers.insert(replacement)
            repairedCount += 1
        }

        if repairedCount > 0 {
            try modelContext.save()
        }

        return repairedCount
    }
}
