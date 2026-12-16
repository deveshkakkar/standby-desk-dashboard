# Design

## Source of truth
- Status: Active
- Last refreshed: 2026-12-15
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
- First use opens a live clock. Tapping its face or the primary action opens the full-screen display without creating a record. Style and color persist independently of saved screens.
- Screens holds named presets, Widgets explains system StandBy setup, and Integrations holds optional connections. Keep the guide available through Help.
- Reference review used the public App Store previews for [Flip Clock](https://apps.apple.com/us/app/id1181028777), [Clocks](https://apps.apple.com/us/app/id6742508073), and [ClockPhone](https://apps.apple.com/us/app/id1481958680). Use prominent time, immediate style feedback and legible controls. No third-party artwork is included.
- Content hierarchy: current state/value first; supporting metadata second; controls last; setup guidance outside the presentation surface.

## Design principles
- One obvious value: the clock or countdown is always the dominant visual.
- Boringly obvious status: phase, progress, and errors must be understood without interpretation.
- Calm depth: use restrained panels, separators, and contrast instead of decorative chrome.
- Motion explains mechanics: split-flap motion follows the physical top-fold/bottom-settle model and respects Reduce Motion.
- Tradeoffs: foreground screens may be richer than widgets; widgets remain glanceable and system-constrained.

## Visual language
- Color: dark neutral foundations with one semantic accent derived from the selected theme.
- Typography: SF Pro Rounded for large time values, monospaced digits, standard system text elsewhere.
- Spacing/layout rhythm: 8-point rhythm; 16–24 point card padding; generous negative space around the primary value.
- Shape/radius/elevation: concentric rounded rectangles, subtle 1-point borders, limited material use.
- Motion: short eased transitions, no ambient looping, Reduce Motion fallback for every meaningful animation.
- Imagery/iconography: SF Symbols only; icons label status rather than decorate.

## Components
- Existing components to reuse: native Picker, Stepper, Toggle, Button, TimelineView, WidgetKit container backgrounds.
- New/changed components: split-flap digit card, focus progress presentation, configuration card, interval summary.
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

## Screens and session controls

- Show a shared minute sample in gallery cards. Keep Play separate from editing.
- Layout, Background and Details open temporary selections. Apply updates the editor draft. Cancel or dismiss discards the selection. Save Screen writes the draft.
- Foreground brightness starts from Night Dimmer. Swipe up to brighten or down to dim. The sun slider and reset control offer the same adjustment without a swipe. The percentage describes only this presentation. Exit discards the adjustment.
- Keep the primary Focus control available when other controls fade. Avoid changing a session when applying visual choices.

## Interaction states
- Loading: render stored state immediately; avoid spinners in the foreground experience.
- Empty: use sensible timer defaults of 25/5, a 15-minute long break after four completed focus rounds, and manual interval starts.
- Error: preserve canonical screen settings and report widget synchronization separately.
- Success: concise saved-state confirmation.
- Disabled: configuration remains available; destructive or conflicting timer changes reset the current cycle explicitly.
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
