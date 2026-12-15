<p align="center">
  <img src="StandbyDeskDashboard/StandbyDeskDashboard/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="112" alt="StandBy Desk Dashboard app icon">
</p>

# StandBy Desk Dashboard

A native, local-first iOS desk companion with customizable clock displays,
interactive StandBy widgets, focus timers, and optional Apple platform integrations.
Built with SwiftUI, SwiftData, and WidgetKit.

[![Source quality](https://github.com/deveshkakkar/standby-desk-dashboard/actions/workflows/source-quality.yml/badge.svg)](https://github.com/deveshkakkar/standby-desk-dashboard/actions/workflows/source-quality.yml)
[![Release readiness](https://github.com/deveshkakkar/standby-desk-dashboard/actions/workflows/release-readiness.yml/badge.svg)](https://github.com/deveshkakkar/standby-desk-dashboard/actions/workflows/release-readiness.yml)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-blue)
![Swift 6](https://img.shields.io/badge/Swift-6-orange)
[![MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**Preparing a public source preview.** No stable release is available yet. Current
full iOS acceptance is incomplete; see the [verification receipt and publication
gates](docs/PUBLIC_RELEASE_READINESS.md). CI badges are live status, not a claim of
release acceptance.

<p align="center">
  <img src="docs/screenshots/widgets.png" width="29%" alt="Actual simulator widget catalog with Pomodoro, Countdown and Habit Check-in">
  <img src="docs/screenshots/screens.png" width="29%" alt="Desk Screen presets and a synthetic Quiet Desk screen">
  <img src="docs/screenshots/minimal-clock.png" width="29%" alt="Minimal Clock foreground display in portrait">
</p>

Actual seeded simulator captures from an earlier release candidate, not the current
remediation revision. [Image provenance and missing captures](docs/screenshots/README.md).
Landscape, additional product journeys and a real-build demo video remain pending.

## Product

Open **Clock** and tap the live preview to go full screen. Choose **Focus** for
the shared timer. Clock remembers your style and color. Use **Screens** to save
named setups or **Widgets** to set up a Lock Screen widget for StandBy.

- **Foreground Desk Screens:** Flip Clock, Minimal Clock and Focus Screen, with
  theme, timezone, 12/24-hour format, date, seconds, caption and dimming controls.
  A presented screen keeps the app awake; burn-in mitigation shifts content.
- **Focus sessions:** configurable Pomodoro focus/break durations, pause/resume,
  reset and skip, shared between the app and widget using persisted timestamps.
- **Eleven registered widgets:** Pomodoro, Countdown, Habit Check-in, Desk Note,
  Quick Counter, Last Done, Routine Checklist, Desk Launcher, Water Goal,
  Medication Check and Quick Expense.
- **Optional Apple integrations:** Calendar, Reminders, HealthKit water logging,
  WeatherKit, Siri/Shortcuts and a Desk Session Live Activity. Permission and
  provisioning requirements vary by service.

Core functionality needs no account or developer backend. Optional integrations
can access personal system stores and use Apple's network services. Read the
[user privacy policy](PRIVACY.md) before placing personal information on a desk display.

## Installation

You need a Mac with full Xcode, an installed iPhone simulator and Swift 6 support.
iOS 17 is the deployment minimum. The hosted matrix uses Xcode 26.2 and tests iOS
26.2 and 18.5; minimum-iOS runtime acceptance remains an explicit open gate.
Command Line Tools alone run the domain subset but cannot build or launch the app.

```sh
git clone https://github.com/deveshkakkar/standby-desk-dashboard.git
cd standby-desk-dashboard
open StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj
```

Select the **StandbyDeskDashboard** scheme and an installed iPhone simulator, then
Run. The checked-in project is the starting point; Ruby generation is optional
unless you add/move sources. Simulator builds should not require the owner's Apple
credentials. That clean-checkout launch is still awaiting fresh hosted verification.

For a physical iPhone, configure your own bundle identifiers, App Group and signing
team using [development setup](docs/development.md). WeatherKit, HealthKit and App
Groups need appropriate capabilities/provisioning. Simulator success does not prove
signed hardware behavior. Preserve the owner's production identifiers when working
on the existing application.

Troubleshooting: use `xcode-select -p` and `xcodebuild -version` to confirm full Xcode
selection; install a matching simulator runtime if the destination is missing.
For shared-storage errors, check that runtime App Group settings match both
entitlements and that the simulator build carries its ad-hoc entitlements. For
WeatherKit failures, check entitlement approval and permission on signed hardware.

## Architecture

The engineering core is reliable state sharing across iOS process lifecycles.
SwiftData is opened only by the application. Widgets read versioned snapshots and
mutate shared interactive records through locked transactions and atomic files.
Timers derive from wall-clock timestamps, so they survive process suspension.

```mermaid
flowchart LR
    App[SwiftUI application] --> DB[(SwiftData)]
    App --> Shared[Versioned App Group snapshots and transactions]
    Shared --> Widgets[WidgetKit extension]
    Intents[App Intents] --> Shared
    App --> Apple[EventKit / HealthKit / WeatherKit]
    App --> Activity[ActivityKit]
```

SwiftData's current automatic configuration can place its files inside the App
Group even though only the app opens it. [Architecture](docs/architecture.md) and
[the storage-location decision](docs/adr/001-swiftdata-storage-boundary.md) explain
this distinction and installed-user migration constraints.

## Platform limitations

Apple controls native StandBy placement, rotation and refresh timing. Public APIs
do not let an app replace the permanent system StandBy clock. Foreground Desk
Screens and expanded Live Activities are separate surfaces, not system clock faces.
WidgetKit refreshes are opportunistic; they do not guarantee exact timer updates.

Sensitive actions may request authentication. System redaction and lock-screen
behavior still need signed-device checks. Always-On/non-Always-On, VoiceOver,
Reduce Motion and live permission-revocation acceptance remain disclosed gates.
There is no completed App Store or stable v1.0.0 release.

## Development

| Location | Responsibility |
| --- | --- |
| `StandbyDeskDashboard/StandbyDeskDashboard` | SwiftUI app, SwiftData models, integrations |
| `StandbyDeskDashboard/Shared` | Versioned snapshots, timers, interaction persistence |
| `StandbyDeskDashboard/StandbyDeskDashboardWidget` | Registered widgets and App Intents |
| `StandbyDeskDashboard/StandbyDeskDashboardTests` | Domain and integration regressions |
| `StandbyDeskDashboard/StandbyDeskDashboardUITests` | UI, accessibility and screenshot journeys |
| `scripts` | Project generation and evidence tooling |

```sh
# Domain tests without an iOS simulator
bash scripts/verify-domain.sh /tmp/standby-domain

# Regenerate after source changes using the documented Ruby/Bundler versions
bundle install
bundle exec ruby scripts/generate_xcode_project.rb
bundle exec bundler-audit check --update
```

Run the complete Xcode **UnitIntegration** and **UI** test plans and Release
analysis using the [test guide](docs/testing.md). Domain tests are supplementary.
Dependencies are build tooling; the application has no third-party framework
package. See [contributing](CONTRIBUTING.md), [security](SECURITY.md),
[changelog](CHANGELOG.md) and [asset provenance](docs/ASSET_PROVENANCE.md).

Licensed under [MIT](LICENSE). Independent project by Devesh Kakkar; not affiliated
with or endorsed by Apple.
