# Architecture

The native SwiftUI app owns configurable foreground Desk Screens and optional
integrations. Eleven registered WidgetKit productivity widgets provide independent,
glanceable surfaces; a Desk Session Live Activity is a separate ActivityKit surface.
Unregistered clock/weather/calendar widget implementations are not gallery features.

```mermaid
flowchart LR
    UI[SwiftUI app] --> DB[(SwiftData screen records)]
    UI --> TX[Locked read-modify-write transactions]
    TX --> JSON[(Atomic versioned App Group JSON)]
    UI --> SNAP[Clock snapshot publisher]
    SNAP --> JSON
    JSON --> WK[WidgetKit timelines]
    AI[Widget App Intents] --> TX
    WK --> AI
    UI --> AP[EventKit / HealthKit / WeatherKit]
    UI --> LA[ActivityKit Desk Session]
```

## Persistence boundaries

Only the app opens SwiftData. Its current automatic configuration may locate the
database in the App Group container: **process ownership is not a private-directory
guarantee**. Preserve that location for installed-user compatibility. See
[ADR 001](adr/001-swiftdata-storage-boundary.md); migration and failure handling still
need Xcode runtime evidence.

The widget does not open SwiftData. Clock snapshots are per-dashboard, versioned
Codable files, discovered by scanning valid snapshots. Publication/removal outboxes
support recovery of screen-to-widget updates. Fallback rendering keeps missing or
unsupported snapshots from crashing a timeline provider.

Interactive state must serialize the complete read-modify-write operation with an
interprocess file lock, then atomically replace the JSON file. Atomic replacement
alone prevents partial reads but cannot prevent lost updates. Legacy defaults are
read only when a canonical file is missing. A successful transaction persists the
canonical file; repeated migration must not replace it from stale defaults.
Corrupt/future data must stop mutations rather than become empty records. Injected
UserDefaults stores exist for legacy tests and do not prove interprocess safety.

Pomodoro persists timestamps and derives phases from wall-clock time. Neither app
nor extension depends on continuous background polling. Widget reload requests are
opportunistic; they are not a precise timer delivery contract.

## Integration and privacy boundaries

Protocol-based services isolate EventKit, HealthKit and WeatherKit. Optional
permissions and network failures have user-facing states. Weather requests can
include precise coordinates if granted; forecast snapshots do not store coordinates.
Weather attribution stays on the attributed app surface. Live Activities may carry
reminder titles and water summaries; see [privacy](../PRIVACY.md).

## Verification boundaries

SwiftPM exercises compatible Foundation domain code. It does not build SwiftUI,
WidgetKit, SwiftData or integration code. Xcode UnitIntegration and UI plans,
Release analysis, real screenshot inspection and signed-device checklists remain
separate mandatory evidence. Source inspection does not prove lock-screen behavior,
SwiftData migration, WidgetKit scheduling, or Always-On operation.
