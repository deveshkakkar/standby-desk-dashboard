import Foundation
import Testing
@testable import StandbyDeskDashboard

struct WidgetCatalogProductivityTests {
    @Test
    func searchAndFiltersComposeAndDualCapabilityWidgetsAppearInBoth() {
        #expect(DeskWidgetKind.matching(query: "  FOCUS session ", filter: .all) == [.pomodoro])
        #expect(DeskWidgetKind.matching(query: "", filter: .interactive).contains(.pomodoro))
        #expect(!DeskWidgetKind.matching(query: "", filter: .configurable).contains(.pomodoro))
        #expect(DeskWidgetKind.nextEvent.capabilities == [.interactive, .informational])
        #expect(DeskWidgetCatalogFilter.allCases == [.all, .interactive, .configurable])
        #expect(DeskWidgetKind.pomodoro.capabilities == [.interactive])
        #expect(DeskWidgetKind.quickCounter.capabilities == [.interactive, .configurable])
        #expect(DeskWidgetKind.matching(query: "", filter: .configurable).contains(.quickCounter))
        #expect(DeskWidgetKind.matching(query: "", filter: .interactive).contains(.nextEvent))
        #expect(DeskWidgetKind.matching(query: "not-a-widget", filter: .all).isEmpty)
    }

    @Test
    func favoritesUseCanonicalOrderWithinFavoriteAndNonFavoriteGroups() {
        let ordered = DeskWidgetKind.ordered(query: "", filter: .all, favoriteIDs: ["deskNote", "clock"])
        #expect(Array(ordered.prefix(2)) == [.clock, .deskNote])
        #expect(Array(ordered.dropFirst(2)) == Array(DeskWidgetKind.allCases.filter { ![.clock, .deskNote].contains($0) }))
    }

    @Test
    func favoritesPersistAndIgnoreMalformedOrUnknownValues() {
        let suite = "WidgetCatalogProductivityTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["pomodoro", "removed-widget"], forKey: WidgetCatalogFavoritesStore.key)
        let store = WidgetCatalogFavoritesStore(defaults: defaults)
        #expect(store.favoriteIDs() == ["pomodoro"])
        store.setFavorite(true, for: "clock")
        #expect(store.favoriteIDs() == ["clock", "pomodoro"])
        defaults.set("not-an-array", forKey: WidgetCatalogFavoritesStore.key)
        #expect(store.favoriteIDs().isEmpty)
        defaults.set(["clock"], forKey: WidgetCatalogFavoritesStore.key)
        let reopened = WidgetCatalogFavoritesStore(defaults: defaults)
        #expect(reopened.favoriteIDs() == ["clock"])
    }

    @Test
    func everyWidgetHasCompleteMetadata() {
        #expect(DeskWidgetKind.allCases.count == 17)
        for widget in DeskWidgetKind.allCases {
            #expect(!widget.metadata.purpose.isEmpty)
            #expect(!widget.metadata.setupSteps.isEmpty)
            #expect(!widget.metadata.caveat.isEmpty)
            #expect(!widget.metadata.actionSummary.isEmpty)
            #expect(!widget.widgetKindIdentifier.isEmpty)
        }
    }

    @Test
    func reloadCoordinatorReloadsEveryRegisteredKindOnce() {
        let reloader = RecordingReloader()
        let coordinator = WidgetCatalogReloadCoordinator(reloader: reloader)
        let result = coordinator.reloadAll()
        #expect(result.count == 17)
        #expect(reloader.kinds == result)
        #expect(Set(reloader.kinds).count == 17)
    }

    @Test
    func diagnosticsDistinguishUnpublishedAndUnavailableGroup() {
        let unpublished = WidgetCatalogDiagnostics(snapshotStore: FakeSnapshotStore(available: true, result: .missing))
        #expect(unpublished.state() == .unpublished("No clock snapshot has been published yet. Open a dashboard to publish widget data."))
        let unavailable = WidgetCatalogDiagnostics(snapshotStore: FakeSnapshotStore(available: false, result: .missing))
        #expect(unavailable.state() == .fallback("The shared App Group is unavailable in this build, so widget data may remain on its fallback state."))
        let corrupt = WidgetCatalogDiagnostics(snapshotStore: FakeSnapshotStore(available: true, result: .corrupt))
        #expect(corrupt.state() == .fallback("The last clock snapshot could not be read. Reloading is safe and best-effort."))
        let unsupported = WidgetCatalogDiagnostics(snapshotStore: FakeSnapshotStore(available: true, result: .unsupportedVersion(99)))
        #expect(unsupported.state() == .fallback("The clock snapshot uses unsupported version 99. Update the app or reload widgets."))
    }

    @Test
    func calendarAccessStateMapsPermissionVariants() {
        #expect(CalendarAccessState(status: .fullAccess) == .authorized)
        #expect(CalendarAccessState(status: .notDetermined) == .notDetermined)
        #expect(CalendarAccessState(status: .denied) == .denied)
        #expect(CalendarAccessState(status: .restricted) == .restricted)
        #expect(CalendarAccessState(status: .writeOnly) == .unavailable)
        #expect(settingsOpenFailureMessage(opened: true) == nil)
        #expect(settingsOpenFailureMessage(opened: false) != nil)
    }
}

private final class RecordingReloader: WidgetTimelineReloading, @unchecked Sendable {
    private(set) var kinds: [String] = []
    func reloadTimelines(ofKind kind: String) { kinds.append(kind) }
}

private struct FakeSnapshotStore: ClockWidgetSnapshotReading {
    let available: Bool
    let result: ClockWidgetSnapshotLoadResult
    var appGroupAvailable: Bool { available }
    func diagnosticLoad() -> ClockWidgetSnapshotLoadResult { result }
    func load() -> ClockWidgetSnapshotLoadResult { result }
    func load(dashboardID: UUID) -> ClockWidgetSnapshotLoadResult { result }
    func availableDashboards() -> [ClockWidgetDashboardReference] { [] }
}
