# First release contract

See the [December 14 launch audit](LAUNCH_AUDIT.md) for newer local execution, fixes and remaining distribution gates. Earlier host limitations below are historical.

## Outcome
A reliable, polished native iPhone app that can be demonstrated to another person without setup coaching. Core Screens and Widgets work offline with no account. Optional Apple integrations request access only when used.

## Scope and authority
Fix demonstrable defects, improve existing surfaces, add meaningful regressions, and prepare a reviewed feature-branch PR. Preserve the original checkout and its uncommitted signing settings. No new dependencies, speculative features, protected-branch push, store submission, or production deployment.

## Acceptance
- Clean launch shows a live clock with one-tap full screen. Widgets is available directly in the tab bar. Help explains the difference between foreground Screens and system StandBy widgets.
- Screen creation, configuration, duplication, pinning, deletion, and relaunch persistence work.
- Flip, Minimal, and Focus fit compact and large iPhones in portrait and landscape, including seconds and 12/24-hour formats.
- Focus start/pause/resume/reset/skip persist correctly; storage failure is visible and never presented as a successful save.
- Foreground controls remain reachable with VoiceOver; Reduce Motion disables flip rotation; foreground awake state is restored on exit.
- Catalog search, filters, favorites, details, and setup guidance describe the shipped widgets accurately.
- Optional permission denial and offline states retain usable core functionality.
- App/widget compilation, unit/integration tests, UI journeys, accessibility checks, and static analysis pass on the candidate head. Evidence gaps are explicit.
- The final implementation receives a separate subagent review; confirmed findings are fixed and rechecked.

## Visual bar
Follow DESIGN.md: calm native hierarchy, consistent spacing, legible primary values, restrained accent color, no clipped content, obvious actions, and useful empty/error states. Evaluate screenshots at compact/large sizes and light/dark appearances before accepting visual changes. A numerical self-rating is not evidence of market percentile.

## Evidence and stop condition
Record exact commands, candidate commit, execution results, screenshots inspected, and remaining hardware/distribution gates here. Finish only after acceptance checks and independent review pass; if the host prevents a required check, exhaust safe alternatives and identify the precise blocker without calling it a pass.

## Current host constraints
- Xcode 16.2 loader fails before project evaluation: CoreDevice references `_XPCTypeBool`, missing from the installed Mercury framework.
- Direct Swift compiler and simctl are available. Direct compilation/preview is supplementary evidence and does not replace Xcode Analyze, XCTest UI execution, or signed hardware checks.

## Initial findings
- Foreground timer actions ignore persistence errors; unavailable App Group defaults can silently report a successful save.
- Foreground clocks use fixed sizing without adequate compact-width adaptation.
- Device checklists refer to removed Desk Clock and Weather gallery entries.

## Candidate implementation after independent review
- Pomodoro uses versioned atomic JSON in the App Group with a file lock around read–modify–write transactions. Existing defaults data migrates on first mutation. Corrupt and newer-version payloads are preserved until explicit recovery or an app update.
- Missing shared storage produces a recovery state in the foreground and widget. Corrupt data can be reset only through an explicit confirmation.
- Weather keeps its snapshot timestamp and marks expired data. WeatherKit values are displayed only alongside cached provider marks and the legal data-source link. New refreshes cache attribution before writing a weather snapshot; failed attribution preserves the previous snapshot. Legacy snapshots without valid attribution require one online retrieval before their values are displayed. Desk Sessions show only generic weather availability, not unattributed weather values.
- Health writes distinguish disconnected, mirrored, and failed outcomes while preserving the local log.
- CI checks out and asserts the exact candidate SHA, signs simulator builds ad hoc so entitlement-bearing paths are exercised, and exports the tested SHA with results. Ad-hoc simulator signing does not prove distribution signing or real StandBy behavior.
- Independent code/architecture reviews informed the repairs. The final verifier passed the latest source repairs with no new confirmed defect, while retaining a PARTIAL overall release verdict because execution and hardware evidence are incomplete.

## Verification status — November 24, 2026
- Last hosted execution: `4bcc476941c63df24bb34f2de44212bee787c1a1`, [run 45349232840](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/45349232840). Both device jobs passed 77 iOS unit/integration tests, 24 supplementary native tests, catalog navigation, largest-text navigation, and Release Analyze. That run deliberately used a focused UI selection, not the full release suite. Its accessibility audit failed and is not an acceptance pass.
- The full UI suite has been restored. Later changes expand largest-text checks, isolate empty-state fixtures, tighten the contrast exclusion to wholly hidden elements, cache attribution before saving weather, and cover timer pause/resume/skip across relaunch. Those new iOS regressions compile but have not executed.
- Fresh local evidence on the final source: 24 supplementary native tests pass; the Debug app module, integration-boundary tests, and full UI test source compile. These checks do not replace iOS XCTest execution or visual acceptance.
- GitHub refused [the full-matrix run at 7053222](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/45350454812) before any steps ran, citing account payments/spending limits. Restoring Actions runner access is required for the hosted matrix.
- Local `xcodebuild -version` works, but project loading still aborts with the CoreDevice/Mercury `_XPCTypeBool` loader error. Only one Xcode installation is available.
- Accessibility contrast, Dynamic Type, and clipping findings remain unresolved until fresh execution and screenshot inspection establish the outcome. Partially visible and unmapped findings remain blocking; screenshots alone are not a contrast test.
- Signed physical StandBy, VoiceOver, Reduce Motion, Always-On/non-Always-On behavior, live WeatherKit attribution, Health writes, and distribution signing remain unverified. Use the device checklists before release.

**Current decision: reviewed candidate, not release-ready.** Resume with the branch head after restoring Actions; run the complete matrix, inspect current screenshots, resolve remaining audit failures, and complete signed-device acceptance. Do not substitute historical device checks or compilation for these gates.

## BB-23 release fixes — December 6, 2026

- Library presets and catalog rows now switch to vertical layouts at accessibility
  Dynamic Type sizes. Titles, summaries, empty-state text and the library footer
  retain semantic fonts/colors and can wrap vertically. The saved-screen action
  moves below its text at accessibility sizes. Audit exclusions were not expanded.
  Earlier commits already converted the reported fixed-size empty-state fonts;
  this pass preserves those fixes and removes the footer's competing icon layout.
- All five protected-resource usage keys are backed by API calls and remain; each
  now names the data read/written and says the connection is optional. WeatherKit
  is enabled in the app entitlement and called by the weather service.
- [APP_PRIVACY.md](APP_PRIVACY.md) records source-backed nutrition-label answers,
  Apple service traffic, local storage and manifest consistency. The source does
  not enforce coarse weather location, so the worksheet explicitly distinguishes
  approximate and precise grants rather than claiming coarse-only transmission.
- Added `App Store screenshots` (`.github/workflows/app-store-screenshots.yml`),
  configured for manual dispatch. GitHub currently lists only the existing release
  workflow; the new workflow must first be registered from the default branch
  before manual dispatch can select this branch. See [GitHub manual workflow
  requirements](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow).
  This task does not authorize changing `main`. Its dedicated `testAppStoreScreenshots`
  uses DEBUG-only fictional data in an in-memory library, skips welcome, and
  captures the widget catalog, screen library and Minimal clock in portrait.
  It requests iPhone 16 Pro Max / iOS 26.2 and iPhone 11 Pro Max / iOS 18.5 on
  `macos-15`, exports xcresult attachments, validates native PNG dimensions
  (1320×2868 and 1242×2688), and publishes separate size artifacts containing
  `fastlane/screenshots/en-US/`. No iPad screenshots or signing-team changes.

Local BB-23 evidence comes from Linux: XML/JSON/YAML parsing, workflow shell
syntax, screenshot-exporter manifest/header fixtures (both sizes; missing/duplicate
images and wrong dimensions rejected), independent source/diff review and whitespace
checks. The review found no blocking source defect; its suggestion to select only
named attachments was implemented and reviewed. This host has
neither `swiftc` nor Xcode; `scripts/verify-domain.sh` requires an Apple toolchain
and cannot run here. No Swift compilation, iOS test execution, accessibility pass,
live Apple integration test, or actual App Store PNG generation is claimed.

After billing/runner access is restored, run the complete Release readiness matrix
and manually dispatch App Store screenshots at the new branch head. Confirm both
pinned Xcode/runtime combinations are installed on the hosted image; the workflow
fails rather than silently substituting a different screen size. Inspect the PNGs,
exercise largest text and light/dark audits (including unmapped/partially visible
findings), and complete signed-device/distribution checks above. These runtime
and visual gates remain open; this source change alone is not release acceptance.

### First hosted BB-23 run and bounded repair

Contrary to the earlier billing refusal, GitHub accepted
[run 47717974964](https://github.com/deveshkakkar/standby-desk-dashboard/actions/runs/47717974964)
at source revision `63a0b76bd30d338dc7e1f74d1fc7a6db9e50ec9f`. Both device
jobs passed supplementary domain and unit/integration steps. Both seeded screenshot tests and Release Analyze passed, but the accessibility audit failed on both devices with contrast,
Dynamic Type (including the semantic-font empty state), and unmapped clipping
findings. The largest-text test stopped on XCTest's 128-character string-identifier
limit before it could validate the long footer. The exporter selected all three named screenshots from the real SE xcresult
manifest and validated their actual 750×1334 headers on Linux. This verifies the
manifest mapping, not the two required App Store sizes, which still need the
dedicated large-device workflow.

The single automated-feedback repair changes both largest-text lookups to label
predicates and uses explicit semantic `Color.primary` for catalog/library primary
text instead of the inherited hierarchical primary style. Library section headings
also use `.headline`; exported screenshots showed those headings remained gray
under the inherited section style. No audit exclusions were added or broadened.
Remaining unmapped findings and semantic-font audit failures are not claimed fixed.
After this repair's checks, hand any remaining/new findings to the owner rather than
starting another automatic repair cycle.

### BB-23 round 2 — explicit follow-up

Round 2 starts at `9d8cafe`, after run `47719190953`: largest text passed
on Pro but SE lost a preset summary while scrolling. Section-header contrast
findings were absent; remaining audit failures included the library empty state,
footer, Capability, partially visible catalog text and unmapped nodes. The audited
fixture has no saved screens or foreground clock, so no clock-face rewrite was
made on the assumption that it caused those nodes.

The footer now has `library.footer`, body-sized label-colored text, and test
lookups by that identifier. Library List identity tracks the actual Dynamic Type
size to recreate cached offscreen cells when text size changes. There are no
Dynamic Type range caps in this library. These changes target the remaining
findings; their success requires hosted audit execution. The catalog picker uses
explicit label color and all tab backgrounds are opaque to avoid text blending
through the tab surface. No audit exclusions changed. Largest-text scrolling uses
small viewport-relative drags rather than full-screen swipes, with diagnostics
that do not query a missing label. A paragraph taller than the SE viewport may
scroll vertically; its full horizontal bounds and increased height remain checked.

The screenshot workflow now runs on PRs touching the app, the workflow or the
exporter, using the exact PR head. This supersedes the manual-registration blocker
above. The existing exporter checks every PNG header before copying, and raises
on dimensions other than the matrix's 1320×2868 or 1242×2688. Linux simulated
manifest/header checks accepted each required size and proved wrong-sized PNGs
exit nonzero before creating output. Workflow YAML, shell syntax and whitespace
checks pass. This is simulated exporter evidence, not generated App Store PNGs.
Swift compilation, accessibility behavior and visual output require macOS CI.

### BB-23 round 3 — library layout and audit diagnostics

This explicitly requested round starts at `8c6db86`, preserving its existing
`library.footer` identifier, Dynamic Type List identity and screenshot workflow.
The library empty state uses `ContentUnavailableView`; its row, footer and screen
rows no longer force a fixed vertical size. The footer lookup scrolls the List
until the identified text exists and is hittable, then positions it in the content
viewport. The library audit runs at the top and again with the entire footer above
the tab bar, with explicit geometry assertions.

Every catalog/library audit finding now records element frame, type, identifier,
label and debug description and attaches an app screenshot. Nil/unavailable
elements remain failures. The former label-only `Desk Screens` clipping exclusion
was removed; no system-chrome exclusion was added without element-level evidence.
The wholly offscreen contrast exclusion remains unchanged and still rejects
partially visible text.

Local evidence for this round is source/diff inspection and `git diff --check` on
Linux. This host has no Swift compiler or Xcode; compilation, text wrapping and
accessibility acceptance require the hosted release matrix at the pushed head.
This is one requested repair pass; report any subsequent findings with the new
element diagnostics rather than starting another automatic repair cycle.

### BB-23 round 4 — picker label, scroll edges and text reachability

Requested repair base: `ff05cd9`; evidence: release-readiness run `47721445036`.
The SE element screenshot `16712F84-A64C-4CE7-8268-DCAB843AACA5.png`
shows an indigo Capability label despite primary/label styling on the Picker.
The label is now separate from the menu, with a vertical arrangement at AX sizes.
Catalog captions/descriptions already use primary text. The logged SE caption
and Habit Check-in summary frames start at y=634/652.5, below the tab bar; the
existing wholly-offscreen-only filter remains unchanged.

The iOS 26 screenshots show underlying text fading around floating bars. Catalog
and library Lists disable scroll edge effects on iOS 26 using Apple's
`scrollEdgeEffectHidden` API; older systems keep their existing behavior.
Toolbar Help/New Screen use primary tint. Tab item appearance explicitly sets
normal label/icon color in all three layouts because setting only
`unselectedItemTintColor` still leaves pale labels in the SE screenshot.
These are rendering repairs, not new audit exclusions: nil/unavailable nodes
remain failures, and no unmapped node is claimed to be conclusively identified.

Style titles and summaries explicitly wrap to their full intrinsic height.
The test uses slow bounded drags to avoid bouncing past a nearly fitting SE
paragraph. For text taller than the viewport it verifies that both first and
last lines can be reached; width and actual Dynamic Type growth checks remain.

Local verification: source/diff review and `git diff --check` on Linux, which has
neither Swift nor Xcode. The hosted iOS 18.5/26.2 matrix must verify compilation,
contrast, AX scrolling and resulting screenshots at the pushed head. No merge
or deployment is authorized; hand further findings back after this repair pass.

### BB-23 round 5 — older SDK compilation

Requested repair base: `8ef3c44`; screenshot build failure: run `47723562289`
(Xcode 16.4, iPhone 11 Pro Max / iOS 18.5). The runtime availability check
alone still asks older SDKs to resolve `scrollEdgeEffectHidden`. The shared
`readableListEdges` helper now also uses `#if compiler(>=6.2)`: older compilers
return the original view; newer compilers retain the iOS 26 runtime check.

Local verification: source/diff review and `git diff --check` on Linux, without
Swift or Xcode. Native Xcode 16.4/26.2 builds and simulator behavior remain for
the hosted screenshot and release-readiness workflows at the pushed head.

### BB-23 round 6 — tab contrast and scroll clearance

Base: `e0da9f0`. Unselected tab icons and titles now use explicit dynamic gray
(0.35 light / 0.75 dark) for all three item layouts, standard and scroll-edge
appearances. The existing opaque background is preserved. Catalog and Desk
Screens Lists add 24 points of bottom scroll-content margin so the last text can
scroll above the floating tab bar.

Audit exclusions require a mapped contrast finding: known catalog row text must
actually intersect the tab bar, or the library's “Start with a style” header must
intersect the navigation bar. Nil-element and non-contrast findings still fail.
The footer is never excluded; its full frame must fit above the tab bar.

Inspected run `47724200510`'s Pro screenshot export: the “Potentially inaccessible
text” attachment (`A3833B5E-701B-40ED-9E96-883F116E3E36.txt`) reports an unmapped
or unavailable element. Its paired screenshot shows footer text behind glass.
Bottom clearance addresses that visible overlap; the attachment does not establish
that overlap as the sole cause, so the finding remains enabled for verification.

Local evidence: `git diff --check`, source review, and calculated gray contrast
against white/black (6.98:1 / 11.45:1). No Swift/Xcode is installed on this Linux
host. Native compilation, actual tab rendering, footer reachability, and the
accessibility audit require the hosted iOS 18.5/26.2 matrix at the new head.

### BB-23 round 8 — actual list extent and settled audits

Base: `1fd9de3`; requested evidence: release-readiness run `47728227379`.
Desk Screens now presents its explanatory text as a Section footer. Both library
and catalog append a separate, accessibility-hidden 48-point clear Section
footer, growing actual List content instead of relying on the ineffective bottom
safe-area padding. The existing compiler/runtime guards now apply hard scroll
edge styling at both top and bottom on iOS 26.

The accessibility audit launches with a debug-only animation-disable argument.
Before each of its three audits it waits for the expected navigation bar and a
one-second XCTest settling interval. Capability already has primary foreground
styling outside the Picker's tint, and style summaries already use primary on
this base; both are preserved. Footer bounds, largest-text reachability assertions,
issue attachments and audit exclusions remain unchanged, including unmapped-node
failures. Catalog screenshots still need reinspection if findings persist; this
change does not claim those nodes are identified or exclude them.

Local verification: source review and `git diff --check` on Linux. Swift/Xcode
are unavailable here; native builds, actual scroll extent, Dynamic Type behavior
and contrast remain for the hosted iOS 18.5/26.2 checks at the pushed head. No
merge or deployment is authorized; further findings return to the requesting
agent after this bounded repair pass.
