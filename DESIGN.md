# Design

## Source of truth
- Status: Active
- Last refreshed: 2026-12-19
- Primary product surfaces: foreground landscape desk screens, WidgetKit gallery, widget configuration, integrations.
- Evidence reviewed: `README.md`, `docs/IMPLEMENTATION_PLAN.md`, `StandbyDeskDashboard/StandbyDeskDashboard/DashboardDetailView.swift`, `StandbyDeskDashboard/StandbyDeskDashboard/WidgetCatalogView.swift`, [Flow](https://www.flow.app/), and Apple’s [Behind the Design: Flighty](https://developer.apple.com/news/?id=970ncww4).

## Brand
- Personality: calm, capable, focused, and quietly premium.
- Trust signals: native controls, honest platform boundaries, persistent offline state, and legible status.
- Avoid: novelty dashboards, redundant system widgets, ornamental gradients, dense control walls, and copied competitor visuals.

## Product goals
- Goals: turn a charging iPhone into a useful landscape desk surface; make focus sessions start in seconds; keep every screen readable across a room.
- Non-goals: replace Apple’s native StandBy faces, become a full task manager, or reproduce Flow/Flighty branding.
- Success signals: a screen can be configured and launched without instruction; its dominant state is readable at a glance; physical-device controls and transitions feel immediate.

## Personas and jobs
- Primary personas: desk workers, students, makers, and people using a spare or charging iPhone as an ambient display.
- User jobs: check time from a distance, run a focus/break cycle, keep one useful piece of context visible, and avoid unlocking the phone.
- Key contexts of use: landscape, charging, low light, reduced luminance, and intermittent direct interaction.

## Information architecture
- Primary navigation: Clock, Screens, Widgets, Integrations. Clock opens first on every ordinary launch. Deep links still go to their named destinations.
- First use opens a live clock. New installations start on Crossing in Cobalt. The whole screen is the clock. Tap the face to reveal or hide controls. Keep the digit baselines, reflection and waterline stationary. Style and color persist independently of saved screens.
- Screens opens saved designs in pinned and recent order. Templates live behind +. Widgets shows examples and setup for the system gallery. Integrations holds optional connections. Help stays at the leading edge.
- Reference review used the public App Store previews for [Flip Clock](https://apps.apple.com/us/app/id1181028777), [Clocks](https://apps.apple.com/us/app/id6742508073), and [ClockPhone](https://apps.apple.com/us/app/id1481958680). Use prominent time, immediate style feedback and legible controls. No third-party artwork is included.
- Content hierarchy: current state/value first; supporting metadata second; controls last; setup guidance outside the presentation surface.

## Design principles
- Lead with one live value. Keep face and background choices inside Customize. Name every color and mark the selection with a check.
- Show the phase, round, remaining time and end time. Replace the deadline with Paused while paused. Omit progress bars in every orientation.
- Calm depth: use restrained panels, separators, and contrast instead of decorative chrome.
- Motion explains mechanics: split-flap motion follows the physical top-fold/bottom-settle model and respects Reduce Motion.
- Tradeoffs: foreground screens may be richer than widgets; widgets remain glanceable and system-constrained.

## Visual language
- Color: Widehour amber for actions on dark surfaces, burnt orange on light surfaces. Background colors belong to the face. Reserve red for destructive actions.
- Typography: SF Pro Rounded for large time values, monospaced digits, standard system text elsewhere.
- Spacing/layout rhythm: 8-point rhythm; 16–24 point card padding; generous negative space around the primary value.
- Shape/radius/elevation: concentric rounded rectangles, subtle 1-point borders, limited material use.
- Motion: short eased transitions, no ambient looping, Reduce Motion fallback for every meaningful animation.
- Imagery/iconography: SF Symbols only; icons label status rather than decorate.

## Components
- Existing components to reuse: native Picker, Stepper, Toggle, Button, TimelineView, WidgetKit container backgrounds.
- Shared components include the live canvas, face choices, background swatches and a pinned draft preview.
- Variants and states: focus/short break/long break; idle/running/paused; preview/full screen; normal/Reduce Motion; system/12-hour/24-hour time; normal/dimmed presentation.
- Token/component ownership: desk-screen tokens remain local to `DashboardDetailView.swift` until a second surface needs them.

## Accessibility
- Target standard: iOS accessibility best practices and automated XCTest audits where stable.
- Keyboard/focus behavior: native controls preserve platform focus behavior.
- Contrast/readability: large values meet high contrast against dark panels; secondary copy is never required to operate the timer.
- Screen-reader semantics: announce phase, timer status, interval lengths, and button actions; do not expose decorative card halves.
- Reduced motion and sensory considerations: replace split-flap rotation with an immediate value update when Reduce Motion is enabled.

## Responsive behavior
- Supported breakpoints/devices: iPhone portrait and landscape editing and full-screen viewing on iOS 17+.
- Layout adaptations: Portrait stacks flip units and enlarges the Focus countdown. Landscape puts the preview beside the editor. Minimal can show the previous and next minute when seconds are off.
- Touch/hover differences: minimum 44-point touch targets; no hover-only behavior.

## Illustrated scenes

- Customize → Scenes and the saved editor share one picker. Crossing keeps its four palettes. Night Line, Alpenglow, Centre Court and Side A have fixed inks.
- Store the optional scene ID separately from the previous look. An unknown ID falls back to that look and survives a read. Selecting a Crossing palette clears the override.
- Use the selected time zone for the minute marker even when Focus replaces the clock digits. The train, sun and ball reverse hourly. The stylus returns to the outer groove every hour. The sun sits behind the digits. The other sprites sit above the foreground.
- Keep the prototype, proofs and films outside the app target. The native scene catalog is app-only.

## Screens and session controls

- Show a shared minute sample in gallery cards. Keep Play separate from editing.
- Clock keeps the current design. Tap Save to open a named copy and Save to keep it. Edit details reveals optional changes. Clear the named receipt on any change of appearance or navigation. Editing a name adds text input. A canceled new design creates no record. Confirm before discarding a dirty draft.
- Show Face and Background directly under the preview. Details holds advanced settings. Classic Rolling uses Minimal and its adjacent-minute preference. The new looks use separate optional preset metadata. Show seconds outside the main digits.
- Tap a saved face or name to open it. Edit changes the same record. Pin, duplicate and confirmed deletion belong in the screen menu. Publish or remove a snapshot only after a successful model save.
- Foreground brightness starts from Night Dimmer. Swipe up to brighten or down to dim. The sun slider and reset control offer the same adjustment without a swipe. The percentage describes only this presentation. Exit discards the adjustment.
- Focus below the clock opens a temporary timer. Choosing Focus in Customize → Classic changes the persistent face. Keep the primary Focus control available when other controls fade. Avoid changing a session when applying visual choices.

## Interaction states
- Loading: render stored state immediately; avoid spinners in the foreground experience.
- Empty: use sensible timer defaults of 25/5, a 15-minute long break after four completed focus rounds, and manual interval starts.
- Error: preserve canonical screen settings and report widget synchronization separately.
- Success: concise saved-state confirmation.
- Save appearance edits independently of timer state. A running or paused timer takes precedence over a change to shared intervals.
- Offline/slow network: desk screens and timer remain fully offline.

## Content voice
- Tone: short, direct, calm.
- Terminology: “Focus,” “Break,” “Screen,” and “interval”; avoid productivity jargon.
- Microcopy rules: describe outcomes, avoid tutorial prose inside the foreground screen, and state Apple platform limitations plainly.

## Implementation constraints
- Framework/styling system: native SwiftUI, SwiftData, WidgetKit, App Intents; no web rendering or third-party UI dependencies.
- Design-token constraints: extend existing themes before adding a new global design system.
- Performance constraints: foreground animation only; widgets rely on archived timeline transitions and budgeted reloads.
- Compatibility constraints: iOS 17 deployment target and Swift 6 language mode.
- Test/screenshot expectations: unit-test timer migration/configuration; UI-test editor and timer controls; physical-device review for motion cadence, landscape fit, and reduced luminance.

## Open questions
- [ ] Validate the approved flip timing on a second iPhone hardware class.
- [ ] Validate minute-cadence burn-in shifting and auto-hiding chrome in a 30-minute powered desk session.
- [ ] Validate 12/24-hour layouts, the 75-percent dimmer, auto-start, long-break cadence, and Skip on physical hardware.
