# Launch audit · December 14, 2026

**Hold distribution.** The first milestone is one dependable Focus session. This review uses the top of the open [PR #3](https://github.com/deveshkakkar/standby-desk-dashboard/pull/3) → [#4](https://github.com/deveshkakkar/standby-desk-dashboard/pull/4) → [#5](https://github.com/deveshkakkar/standby-desk-dashboard/pull/5) stack, `14d0b8c363a0e428765a80a5b56972d7a18b3a0e`, plus the repairs in this revision. Retain the foreground Screens and first-party widget scope.

## Findings and repairs

- Xcode 26.6 rejected delayed Live Activity cleanup under Swift 6 isolation. Cleanup now retains the session ID across the delay and looks up only that activity outside the main actor. Test ending and replacing a session before the original deadline on hardware.
- A newer timer payload containing an unknown phase offered destructive recovery. An independent review also identified a stale reset confirmation that could overwrite a session repaired by another process. Check the version on decode failure and recheck corruption under the write lock. Regression coverage verifies future bytes and newly valid sessions survive.
- Pomodoro and Live Activity countdowns now use bounded intervals to avoid counting upward after the deadline while iOS delays refresh. Phase changes still depend on system scheduling. Water Goal displays the selected unit abbreviation.
- The iOS simulator logged a successful first-launch SwiftData recovery in the shared App Group. Retain this storage location and check upgrade persistence with existing records before any migration.

## Evidence

- All six jobs in [Release readiness](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/48007292283) and [Source quality](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/48007292287) had zero steps. Each check annotation cited failed payments or a spending limit. These failures predate the repository becoming public. Check the latest PR runs for current evidence.
- Xcode 26.6 (17F113), Swift 6.3.3. The process harness passed concurrent writes, migration, rollback, corruption, future schema, unavailable storage and rollover. SwiftPM passed 45 tests including the new simulated 25-minute deadline, app/widget reload and recovery cases. This advances an injected clock without waiting 25 minutes on a device.
- The iPhone SE (3rd generation), iOS 18.3.1, passed 86 UnitIntegration tests after the storage and concurrency repairs. The bounded widget display changes followed this run.
- Bundler Audit found no advisories for the locked gems on December 14. Two clean regenerations matched the checked-in project byte for byte. Both simulator bundles contain privacy manifests.

- Release Analyze passed on the revised simulator build. The original SE UI run passed the seeded screenshots, catalog search/favorites and all competitor-gap widget detail journeys. The scrolled library audit reported an unmapped contrast failure. The run was interrupted during screen configuration to retest the updated layout. No accessibility exclusions or timeouts were relaxed.
- The original 6.9-inch screenshot job produced three 1320×2868 PNGs on iPhone 16 Pro Max with iOS 18.3.1. Inspection showed synthetic content, intact main actions and a portrait rotation hint. SE screenshots showed the guidance crowded against the bottom bar. The revision replaces the large empty-state graphic with two lines of guidance and attaches a shorter footer directly to My Screens.

- On the revised iPhone 16 Pro Max build, the accessibility audit, seeded screenshot journey and Focus start, pause, relaunch, resume, skip and reset journey passed. The updated screenshots show the entire shorter footer, intact preset rows and synthetic records. On SE, the maximum-text journey passed after increasing short corrective gestures beyond the scroll threshold. The compact audit still flagged the section headings after scrolling a few points. Shortening the footer to fit at standard size resolved the observed failure. Both the unchanged accessibility audit and the seeded screenshot test passed on rerun. Full final matrix results remain required.

## Reproduction

Run from the project root with Xcode 26.6 selected. Use an empty scratch directory for each result bundle.

```sh
bash scripts/verify-domain.sh /tmp/standby-domain
swift test --scratch-path /tmp/standby-domain/build
project=StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj
destination='platform=iOS Simulator,name=iPhone SE (3rd generation),OS=18.3.1'
for plan in UnitIntegration UI; do
  xcodebuild test -project "$project" -scheme StandbyDeskDashboard -testPlan "$plan" \
    -destination "$destination" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
done
xcodebuild analyze -configuration Release -project "$project" -scheme StandbyDeskDashboard \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro Max,OS=18.3.1' \
  ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
```

## Remaining acceptance

1. Run both full plans and Release analysis on the final revision on compact and modern hardware or simulators. Include iOS 17 compatibility. The iOS 26.5 large simulator run was interrupted during startup under heavy host load.
2. Inspect actual 1320×2868 and 1242×2688 screenshot sets from the final build, including the layout at maximum text size separately. Prior previews cannot satisfy this gate.
3. Complete the [signed device checklist](PHASE1_DEVICE_TEST.md) and [integration checks](INTEGRATIONS_DEVICE_TEST.md). Include VoiceOver, Reduce Motion, Always-On and standard displays, denied permissions, locked-display privacy and live Apple services. A signed device was unavailable.
4. Verify signing, App Group and service entitlements, archive validation, the public policy and support URLs, [privacy worksheet](APP_PRIVACY.md) and [asset rights](ASSET_PROVENANCE.md) before distribution. Redistribution rights and MIT approval are documented in the existing provenance record. No app was submitted.

Use [the test instructions](testing.md) and the checked-in screenshot workflow. Simulator ad hoc signing cannot establish distribution readiness.
