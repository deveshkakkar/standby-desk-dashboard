# Widehour · iOS handoff

## Paste into Astra Codex

Implement the attached Widehour design in the current native iOS checkout of deveshkakkar/standby-desk-dashboard. This folder supersedes the earlier Horizon and ferry-icon instructions. Read FEATURES.md, CLOCK-DESIGN.md and Widehour-App-Store.md. Compare Widehour-Features.png, Widehour-Review.png and the individual States with the working app before editing. Make and test the changes. Preserve the current branch and all uncommitted work. Keep everything local. Do not reset, rebase, commit, push, reserve a name, alter App Store Connect or publish.

Use Widehour as the local Home Screen display name. Prepare “Widehour: Digital Desk Clock” and “Focus Timer & StandBy Widgets” as local US listing copy only. Preserve technical target names, scheme, bundle identifiers, entitlements, App Groups, stores, widget kinds, deep links and existing data. If the checkout is older than the user's Horizon work, call out the missing changes and avoid applying earlier patches over it.

Install the supplied reflected 12 icon. Open directly to the live clock. Make Crossing in Cobalt the initial appearance for a new install, with no required setup. Preserve the appearance of returning users. Time is the main attraction. The smaller ferry belongs only on Crossing. Keep Flip and Rolling. Use the existing SwiftUI clock, timer and persistence models. Build the features on the real scene, including the optional single detail above the time, the paused Focus shortcut with its exact value, brightness and reset, and the live Customize sheet. Keep the system widget catalog and integration features available. Preserve existing functionality the prototype omits. Do not ship the web prototype, samples or film in the app.

Build and test the final local revision. Compare the same native build against the reference images at small and large sizes in both orientations. Fix discrepancies before reporting. Provide changed files, test output, an uncut first-use and return demo, icon screenshots, native-versus-reference comparisons, tap counts and remaining physical-device gaps.

## What to open

- Widehour-Listing.png shows the proposed title, subtitle, icon and first three store screenshots. Widehour-App-Store.md has the full listing draft.
- Widehour-Features.png pairs the clock with a paused session and Customize. Widehour-Review.png shows ordinary controls, brightness settings and the widget catalog.
- States/ contains 34 exact-size design studies for 17 situations in two orientations. Screens/ contains six resting references. Widehour-Collection.png shows the three faces. These are drawn design targets, not native device captures.
- Open Widehour.html in a browser. It is a local interactive study for comparing layout and actions. Display → Preview time → 10:21 loads the reference minute. Display → Preview time → Live restores current time. Use “?demo&paused” on a fresh copy to open the illustrated 24:46 paused fixture. Date, weather, event, note and widget examples are synthetic. Preview time, resettable example data and the simplified session engine belong only in this study.
- The full-screen clock is drawn while the app is open. Widget placement in iOS StandBy is separate. Preserve that distinction in both the implementation and the listing.

## Identity

Use Identity/AppIcon.appiconset as the square, opaque 1024 × 1024 source. Confirm the active target and catalog before merging. Earlier builds used StandbyDeskDashboard/StandbyDeskDashboard/Assets.xcassets/AppIcon.appiconset. Keep the existing format if it has changed. Preserve appearance variants, generate any needed sizes and let iOS supply the corners. Update the former peach or boat emblem wherever it remains.

Identity/Vector holds three editable SVG masters. The 12 uses flat ice #DFF6FF above cobalt cuts #1663FF and #1B6CFF on midnight #05143C. The amber signal #FFCD4B anchors the left edge. Keep the gap between the digits. Use the full logo on dark surfaces. Identity/Widehour-Logo.png is transparent. Identity/WidehourMark.imageset has a three-stripe variant for a 30 pt portrait header, exported at 1×, 2× and 3×. Decorative marks stay out of the accessible time label and disappear when controls hide. On a light header put the mark on a small navy ground. Omit the mark in compact landscape.

```swift
Image("WidehourMark")
    .renderingMode(.original)
    .resizable()
    .scaledToFit()
    .frame(width: 30, height: 30)
    .accessibilityHidden(true)
```

## Reference verification

The prototype logic was checked with a simulated DOM, a controlled clock and actual canvas rendering in Node. This includes all 1,440 minute transitions, 168 sample frames, 12 looks, gesture and save behavior, exact pause and reentry, nested saved-screen exit and brightness restoration. The controls in States are rendered design studies. Browser layout, native builds, VoiceOver, real widget synchronization and overnight hardware behavior still require verification.

To rebuild from Source/ use Node 20+ and @napi-rs/canvas. Run node build.cjs then node check.cjs. Use node states.cjs to regenerate the concept frames and listing boards. See CLOCK-DESIGN.md for the scene layers and optional film export. Inter and DM Mono licenses accompany the demonstration fonts. The iOS interface can use native system fonts for controls.
