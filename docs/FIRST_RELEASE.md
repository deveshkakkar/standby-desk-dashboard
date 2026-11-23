# First release contract

## Outcome
A reliable, polished native iPhone app that can be demonstrated to another person without setup coaching. Core Screens and Widgets work offline with no account. Optional Apple integrations request access only when used.

## Scope and authority
Fix demonstrable defects, improve existing surfaces, add meaningful regressions, and prepare a reviewed feature-branch PR. Preserve the original checkout and its uncommitted signing settings. No new dependencies, speculative features, protected-branch push, store submission, or production deployment.

## Acceptance
- Clean launch explains foreground Screens versus system StandBy widgets and permits either starting path.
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
