// swift-tools-version: 6.0
import PackageDescription

// A simulator-free subset of the production module. The Xcode project owns the
// iOS application, integrations and UI tests; no parallel implementation lives here.
let package = Package(
    name: "StandbyDeskDomain",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "StandbyDeskDashboard",
            path: "StandbyDeskDashboard",
            sources: [
                "Shared/AppGroupIdentifiers.swift",
                "Shared/ClockWidgetTimelineSchedule.swift",
                "Shared/PomodoroWidgetState.swift",
                "Shared/SharedStateStorage.swift",
                "Shared/WidgetInteractionState.swift",
                "Shared/WidgetUtilityState.swift",
                "Shared/CompetitorGapState.swift",
                "Shared/WidgetIdentifiers.swift",
                "Shared/StandbyDeskURLRoute.swift",
                "StandbyDeskDashboard/DeskWidgetKind.swift",
                "StandbyDeskDashboard/WidgetCatalogDomain.swift"
            ]
        ),
        .testTarget(
            name: "StandbyDeskDomainTests",
            dependencies: ["StandbyDeskDashboard"],
            path: "StandbyDeskDashboard/StandbyDeskDashboardTests",
            sources: [
                "PomodoroWidgetStateTests.swift",
                "ClockWidgetTimelineScheduleTests.swift",
                "WidgetInteractionStateTests.swift",
                "WidgetUtilityStateTests.swift",
                "CompetitorGapWidgetTests.swift",
                "SharedStateStorageTests.swift"
            ]
        )
    ]
)
