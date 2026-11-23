# Standby Desk Dashboard — Implementation Plan

## Status

- Product requirements interview: complete
- Leader plan: complete
- Critic review: approved after revision
- Architect review: pending because the configured Architect model was unavailable
- Formal Ralplan consensus: pending Architect approval
- Phase 0 foundation: implemented and simulator-verified (app target, widget extension, shared App Group, schemes, and test plans)
- Phase 1 physical widget vertical slice: code complete for versioned snapshot publication, atomic App Group storage, configurable clock rendering, targeted reload requests, and safe fallbacks; core physical behavior has passed on the user’s device, with the dual-hardware/reboot matrix still pending
- Widget gallery: 11 differentiated `systemSmall` widgets remain after removing native-overlap clock, reminders, calendar, world-clock, and weather entries
- Connected integrations: Desk Session Live Activity, Apple Reminders, five App Shortcuts, HealthKit water sync, and WeatherKit are code-complete; signed-device validation remains pending
- Foreground Desk Screens: the dashboard-management tab has been replaced by configurable Flip Clock, Minimal Clock, and Focus Screen presentations; physical landscape and extended-runtime validation remain pending

## Product outcome

Build a native iPhone productivity desk dashboard with two complementary presentation surfaces:

1. Configurable full-screen SwiftUI Desk Screens with constrained, reliable presentation styles.
2. Focused WidgetKit widgets designed for Apple's StandBy two-panel layout.

The MVP is offline-first, needs no account, and keeps all initial offline features free. Online dashboards, synchronization, subscriptions, sharing, and third-party services are post-MVP and require separate ROI validation.

## Scope

### MVP

- Native SwiftUI iPhone application
- WidgetKit extension supporting StandBy through `systemSmall`
- Configurable foreground landscape Desk Screens
- Clock
- Read-only calendar agenda
- Local tasks
- Focus timer
- Focused Pomodoro timer widget for `systemSmall` and StandBy
- Configurable focus and break lengths shared by the Pomodoro widget and foreground Focus Screen
- Foreground Flip Clock with independently animated top and bottom card halves plus Reduce Motion fallback
- Imported photos
- Local notes
- Habit tracking
- Flip Clock, Minimal Clock, and Focus Screen presets
- Full-screen desk display
- Native animation system
- StandBy setup guidance and diagnostics
- VoiceOver, Dynamic Type, sufficient contrast, and Reduce Motion behavior

### Explicit non-goals

- Browser or web rendering
- Android or web applications
- Teams or shared dashboards
- Accounts, cloud synchronization, or subscription enforcement in the MVP
- Arbitrary third-party productivity integrations beyond the five approved Apple-platform integrations
- Control over Apple's StandBy page selection, Smart Rotate, refresh timing, or display timeout
- Widget families beyond `systemSmall`

## Planning principles

1. Offline functionality must feel complete without an account or subscription.
2. Native quality, accessibility, and energy efficiency outrank visual novelty.
3. Physical-device WidgetKit validation happens before editor expansion.
4. The product must explain platform limitations rather than imply control over Apple-owned behavior.
5. Online services enter scope only after their user value exceeds authentication, API, support, and maintenance costs.

## Platform contract

- Minimum deployment target: iOS 17.0
- Build using the current stable Xcode and Swift toolchain when implementation begins
- Technologies: SwiftUI, WidgetKit, ActivityKit, SwiftData, App Intents, EventKit, HealthKit, WeatherKit, Core Location, PhotosPicker, UserNotifications
- Validate on an Always-On Pro iPhone and a non-Always-On iPhone
- Validate the latest supported patch releases of iOS 17, iOS 18, and the current stable iOS release
- Test StandBy while the device is landscape, charging, and locked
- Treat widget reload requests as best-effort and never promise a fixed propagation time

## Architecture decision

Use a modular SwiftUI monolith containing a main application and WidgetKit extension.

```text
iOS Application
├── Desk Screen library and configuration
├── Full-screen desk display
├── Local SwiftData store
├── Component modules
└── Widget snapshot publisher
          │
          ▼
Shared App Group
└── Versioned, atomic JSON snapshots
          │
          ▼
WidgetKit Extension
└── StandBy-optimized systemSmall widgets
```

The application and widget share semantic domain models but use distinct renderers. The application renderer owns constrained foreground screen styles. The widget renderer maps the relevant shared state into the `systemSmall` presentation.

### Alternatives rejected

- Embedded web renderer: conflicts with the native-only requirement and cannot power WidgetKit.
- Fully duplicated native models: creates behavioral and migration drift.
- Direct widget access to the SwiftData store: increases extension reliability and migration risk.

### Accepted consequence

The widget extension requires explicit model-to-snapshot mapping. This additional code is accepted to keep the extension deterministic, small, and resilient.

## Persistence and widget snapshots

- SwiftData is the canonical application store and remains app-private.
- The widget extension never opens the SwiftData database.
- The app publishes minimal, versioned `Codable` snapshots into an App Group.
- Snapshot publication writes a temporary file and atomically replaces the prior snapshot.
- The app calls `WidgetCenter.reloadTimelines` after publication without assuming when WidgetKit will refresh.
- Missing or corrupt snapshots render a bundled fallback.
- Transient failures retain the last valid snapshot.
- Newer unsupported snapshot versions render a safe fallback.
- Migration fixtures cover every released snapshot version.

Widget configuration identifies the applicable saved screen or independent widget settings without implying that iOS can place widgets automatically.

## Foreground Desk Screens

- Three constrained styles: Flip Clock, Minimal Clock, and Focus Screen
- Persistent theme, timezone, system/12-hour/24-hour format, date, seconds, night dimmer, and caption configuration
- Preview, launch, pin, duplicate, and delete operations
- Existing dashboard records migrate in place through optional SwiftData fields
- Foreground presentation disables auto-lock only for its lifetime and restores the previous setting on exit
- Portrait presentation gives explicit landscape guidance
- Apple’s native StandBy clock gallery remains system-owned; the app does not claim to add faces to it

## Component contracts

### Clock

- Local or selected timezone
- System-aware 12/24-hour formatting
- Static and animated numeric styles

### Calendar

- Read-only EventKit agenda
- No event creation in the MVP
- Authorized, denied, restricted, and revoked states
- Date-only fallback when agenda access is unavailable

### Tasks

- Application-local creation, editing, ordering, completion, and deletion
- Apple Reminders full-access permission, incomplete-task fetch, and explicit completion
- Keep local tasks usable when Reminders is unavailable or denied

### Focus timer

- Persist `startedAt`, `endAt`, and timer state
- Derive remaining time from wall-clock timestamps
- Reconcile within one second when returning to the foreground
- Optionally auto-start the next interval from the previous wall-clock deadline
- Support configurable long breaks after 2–6 completed focus rounds
- Schedule a local completion notification
- Do not depend on continuous background execution
- Publish a minimal versioned Pomodoro snapshot containing phase, state, start/end timestamps, configured work/short-break/long-break durations, auto-start preference, completed focus rounds, and dashboard identity
- Render work, short-break, and long-break phases in a configurable `systemSmall` widget without promising exact refresh timing
- Use self-updating timer text and timeline boundaries rather than per-second widget reloads
- Route Start, Pause, Resume, Skip, and Reset widget actions through app-owned App Intents that update canonical SwiftData, republish the snapshot, and request a targeted timeline reload
- Preserve the last-known-good timer presentation across app termination and reboot; missing, corrupt, or unsupported snapshots render a bundled fallback
- Provide Reduce Motion, reduced-luminance, VoiceOver, and non-color-only phase distinctions

### Photos

- Import explicitly selected images through PhotosPicker
- Store downsampled private copies for dependable offline rendering
- Remove EXIF and location information unless a future feature explicitly requires it
- Deleted source assets must not break an existing dashboard

### Notes

- Local plain text with a documented size limit
- Rich text and synchronized Markdown remain post-MVP

### Habits

- Daily or selected-weekday recurrence
- Store completion by local calendar date and timezone
- Document streak rules
- Cover midnight, daylight-saving, and timezone changes with fixtures

## Native motion system

Create reusable native motion tokens inspired by Anime.js and Motion:

- Spring presets
- Sequenced entrance transitions
- Numeric content transitions
- Matched geometry for editor movement
- Gesture feedback
- Component-specific state transitions

Every animation has a Reduce Motion replacement. Infinite decorative animations are disabled by default. Widget animation is data-triggered, lasts no longer than two seconds, becomes static under reduced luminance, and never carries information without a nonanimated equivalent.

## Delivery phases

### Phase 0 — Project foundation

- Create the Xcode project, application target, widget extension, App Group, test plans, schemes, and platform contract.
- Record the exact Xcode and Swift versions.

### Phase 1 — Physical widget vertical slice

- Implement the clock domain model.
- Publish an atomic versioned snapshot.
- Render a configurable `systemSmall` widget.
- Request a timeline reload.
- Validate real StandBy behavior on both hardware classes.
- Confirm reduced-luminance behavior and survival across force-quit and reboot.

Stop architecture expansion until this phase passes.

### Phase 2 — Domain and persistence

- Implement migration-safe Desk Screen configurations, themes, saved presentation settings, and snapshot schemas.

### Phase 3 — Screen configuration foundation

- Implement constrained style selection, preview, theme/time/date/caption controls, duplication, deletion, and pinning.

### Phase 4 — Productivity components

- Implement calendar, local tasks, imported photos, habits, permissions, and failure states.

### Phase 5 — Full-screen desk mode

- Implement foreground landscape presentation, native clock/timer motion, accessibility behavior, auto-lock restoration, burn-in mitigation, and energy tuning.
- Current foreground checkpoint: Flip Clock and configurable Focus Screen passed physical review; per-screen minute-cadence burn-in shifting and auto-hiding chrome are implemented pending device validation.

### Phase 6 — Widget completion

- Implement focused component widgets, including the interactive Pomodoro timer widget, configuration, deep links, previews, snapshot fallbacks, and setup diagnostics.

### Phase 6A — Connected desk integrations

- Implement a maximum-eight-hour Desk Session Live Activity for the supported full-screen StandBy experience.
- Add Apple Reminders read/complete, HealthKit dietary-water logging, WeatherKit snapshots, and public App Shortcuts.
- Preserve local widget behavior when permissions, entitlements, location, or network access are unavailable.
- Validate every connected boundary on a signed physical device before release readiness.

### Phase 7 — Release preparation

- Add StoreKit entitlement seams without activating a paywall.
- Run the full quality matrix.
- Prepare TestFlight and App Store assets.

## MVP acceptance criteria

1. From a clean install in airplane mode, a user can create, configure, launch, and persist a Desk Screen without an account.
2. Force-quitting and reopening retains screen style, theme, timezone, date, seconds, and caption settings with zero network requests.
3. Flip Clock, Minimal Clock, and Focus Screen presets instantiate correctly and remain editable.
4. Full-screen presentation restores the prior auto-lock behavior after every exit path.
5. Timer foreground reconciliation is accurate within one second after suspension.
6. Calendar behavior works for authorized, denied, restricted, and revoked access.
7. Photo import handles cancellation, multiple selections, and large images.
8. Habit behavior passes midnight, DST, timezone-change, recurrence, and streak fixtures.
9. Widgets handle missing, corrupt, stale, and migrated snapshots.
10. Physical StandBy testing passes on Always-On and non-Always-On devices.
11. VoiceOver, Dynamic Type, contrast, and Reduce Motion audits pass.
12. No paywall blocks offline functionality.
13. The Pomodoro widget restores the correct phase and remaining time after suspension, force-quit, and reboot; its controls mutate canonical state and never depend on continuous extension execution.

## Performance and energy targets

- Warm dashboard opening: at most 500 ms p95
- Cold dashboard opening: at most 1.5 seconds p95
- Editor interactions: average at least 55 fps on an iPhone 13 baseline
- No main-thread stall longer than 250 ms during standard editing
- A 30-minute desk session produces no crash or critical thermal state
- Memory growth after the first five minutes remains below 10 percent

## Verification strategy

- Unit tests for domain models, layout, collision handling, migrations, timer calculations, habit rules, and snapshot serialization
- Integration tests for SwiftData, App Group publication, permission adapters, and notifications
- UI tests for creation, editing, templates, permission fallbacks, and Reduce Motion
- Widget previews and snapshot fixtures across device, appearance, content-size, and luminance states
- Xcode Analyze
- Instruments runs for animation hitches, memory, energy, and thermal behavior
- Manual physical StandBy matrix

Expected commands after scaffolding:

```sh
xcodebuild build -scheme StandbyDeskDashboard
xcodebuild test -scheme StandbyDeskDashboard -testPlan UnitIntegration
xcodebuild test -scheme StandbyDeskDashboard -testPlan UI
```

## Pre-mortem

| Failure | Mitigation and evidence |
| --- | --- |
| Widgets are stale or broken on hardware | Phase 1 hardware gate, atomic snapshots, safe fallbacks, physical matrix |
| Permissions are revoked or limited | Central adapter state machines, activation-time checks, explicit fallback UI, UI tests |
| Motion or timers harm battery life or accessibility | Motion budgets, Reduce Motion coverage, wall-clock timers, 30-minute Instruments run |
| Editor scope becomes unmanageable | Constrained grid and documented component size contracts |
| Future synchronization corrupts local state | Stable identifiers, versioned schemas, migration fixtures |

## Post-MVP candidates

- Accounts and cloud synchronization
- Online dashboards
- Subscription enforcement
- Third-party productivity services
- Shared dashboards and collaboration
- Additional widget families
- Premium offline components or themes after separate validation

## Staffing and execution handoff

- Primary executor: project skeleton, domain model, persistence, and editor
- Designer: editor interaction, motion language, and accessibility review
- Test engineer: fixtures, device matrix, automation, and verification evidence
- Verifier: final requirement-to-evidence audit

Use durable goal tracking for sequential implementation. Use bounded native subagents for design and test reviews. Use coordinated team execution only when editor, widget, and verification lanes have explicitly non-overlapping ownership.

Formal consensus requires one remaining action: rerun the Architect review using a supported configured model and record an approving verdict before treating the Ralplan gate as complete.
