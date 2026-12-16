# Testing and release evidence

Use an absolute scratch output directory outside the repository. Domain checks
use supported SwiftPM discovery, not `Testing.__swiftPMEntryPoint()`:

```sh
bash scripts/verify-domain.sh /tmp/standby-domain
```

This compiles production Foundation components and executes their Swift Testing
regressions on macOS. It neither launches iOS nor tests platform entitlements.
Run process-boundary persistence verification as documented in its script; injected
UserDefaults tests alone do not prove cross-process consistency.

With full Xcode installed, choose an installed iPhone simulator from
`xcrun simctl list devices available` and run **both complete plans**:

```sh
xcodebuild test -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj -scheme StandbyDeskDashboard -testPlan UnitIntegration -destination 'platform=iOS Simulator,name=iPhone 16 Pro' CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
xcodebuild test -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj -scheme StandbyDeskDashboard -testPlan UI -destination 'platform=iOS Simulator,name=iPhone 16 Pro' CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
xcodebuild analyze -configuration Release -project StandbyDeskDashboard/StandbyDeskDashboard.xcodeproj -scheme StandbyDeskDashboard -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=-
```

The hosted release matrix records exact candidate SHAs and artifacts for full
UnitIntegration/UI plans and Release analysis on modern and compact iPhones.
Source quality uses the synthetic PR merge ref. Forks get read-only tokens and no
signing credentials; no privileged workflow executes fork code.

A release receipt must distinguish executed tests, compilation, prior revisions,
fixtures and environment gaps. Do not count generated screenshots as accessibility
acceptance or substitute a focused test for the complete plan. Audit light/dark,
maximum Dynamic Type, compact portrait and landscape, VoiceOver and Reduce Motion.
Minimum iOS 17 runtime compatibility needs its own evidence; testing iOS 18/26 does
not establish it. Debug and Release builds must include the widget extension.

The screenshot workflow runs `testAppStoreScreenshots` with seeded data, exports
attachments and validates sizes. Inspect every image for real personal data and
layout problems before committing it. Preserve run and tested-head provenance.

For signed hardware follow [Phase 1](PHASE1_DEVICE_TEST.md),
[integrations](INTEGRATIONS_DEVICE_TEST.md) and [first release](FIRST_RELEASE.md).
A public preview can disclose unavailable hardware checks. Stable/App Store
acceptance requires those gates. See [current readiness](PUBLIC_RELEASE_READINESS.md).

Current local environment limitation: the installed Swift 6.3.3 Command Line Tools
lack `lib_TestingInterop.dylib`. The SwiftPM bundle compiles but its runtime loader
fails before tests run. `python3 scripts/verify-shared-state-processes.py` independently
executes process concurrency, migration, rollback, unavailable-storage and
corrupt/future-preservation checks. Keep this executed evidence separate from the
compile-only Swift Testing suite. Full Xcode runtime verification remains required.
