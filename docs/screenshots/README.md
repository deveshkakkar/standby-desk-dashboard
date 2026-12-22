# Widehour screenshot gallery

[Project overview](../../README.md) · [Clock faces](#clock-faces) · [Everyday controls](#everyday-controls) · [Compact layouts](#compact-layouts) · [Debug trial](#debug-trial) · [Source map](#source-map)

The [CSV index](index.csv) lists repository-relative paths, interface mode, device, orientation, pixel dimensions and the original XCTest attachment names.

These native iOS screenshots are available directly in the repository. Each filename
identifies the scene or action. Open a PNG for a closer look. For the default journey,
start with [the clock](clocks/crossing-landscape.png), [reveal controls](clocks/controls.png),
then open [Customize](clocks/customize.png) or [Display](clocks/display.png).

## Clock faces

The first six rows are the illustrated scenes. New installs start on Crossing in Cobalt.
Portrait stacks the hour above the minutes. Landscape puts them side by side.

| Face | Portrait | Landscape |
| --- | --- | --- |
| **Crossing**<br>Ferry and reflected numerals in Cobalt | <img src="clocks/crossing-portrait.png" width="146" alt="Crossing in portrait"> | <img src="clocks/crossing-landscape.png" width="460" alt="Crossing in landscape"> |
| **Night Line**<br>Train and city lights above the viaduct | <img src="clocks/night-line-portrait.png" width="146" alt="Night Line in portrait"> | <img src="clocks/night-line-landscape.png" width="460" alt="Night Line in landscape"> |
| **Alpenglow**<br>Sun behind dark numerals over mountain ridges | <img src="clocks/alpenglow-portrait.png" width="146" alt="Alpenglow in portrait"> | <img src="clocks/alpenglow-landscape.png" width="460" alt="Alpenglow in landscape"> |
| **Centre Court**<br>Tennis ball and shadow at the net | <img src="clocks/centre-court-portrait.png" width="146" alt="Centre Court in portrait"> | <img src="clocks/centre-court-landscape.png" width="460" alt="Centre Court in landscape"> |
| **Side A**<br>Stylus over the record grooves | <img src="clocks/side-a-portrait.png" width="146" alt="Side A in portrait"> | <img src="clocks/side-a-landscape.png" width="460" alt="Side A in landscape"> |
| **Floodlights**<br>Goal and two lamp towers, with controls visible in landscape | <img src="clocks/floodlights-portrait.png" width="146" alt="Floodlights in portrait"> | <img src="clocks/floodlights-landscape.png" width="460" alt="Floodlights in landscape"> |
| **Flip**<br>Split-flap hours and minutes | <img src="clocks/flip-portrait.png" width="146" alt="Flip in portrait"> | <img src="clocks/flip-landscape.png" width="460" alt="Flip in landscape"> |
| **Rolling**<br>Adjacent minutes above and below the current minute | <img src="clocks/rolling-portrait.png" width="146" alt="Rolling in portrait"> | <img src="clocks/rolling-landscape.png" width="460" alt="Rolling in landscape"> |

## Everyday controls

| Tap the clock to reveal actions | Customize → Scenes | Display → Ambient Motion |
| --- | --- | --- |
| ![Clock actions above and below the time](clocks/controls.png) | ![Crossing colors and the five other scenes](clocks/customize.png) | ![Brightness and display settings with motion off](clocks/display.png) |

| Motion enabled | Paused Focus | Return to the clock |
| --- | --- | --- |
| ![Ambient Motion turned on below brightness](clocks/motion-on.png) | ![Night Line showing a paused Focus interval](clocks/focus-paused.png) | ![Wall clock with the paused interval in the Focus shortcut](clocks/focus-shortcut.png) |

| Save a copy | Confirmation | Screens | Edit |
| --- | --- | --- | --- |
| ![Save screen with a suggested name](clocks/save.png) | ![Confirmation above the clock](clocks/saved.png) | ![Named screens in the library](screens.png) | ![Editing a saved clock with Side A selected](clocks/edit.png) |

| Classic minimal clock | Widgets in light appearance | Widgets in dark appearance |
| --- | --- | --- |
| ![Minimal clock with temporary session controls](minimal-clock.png) | ![Light widget catalog showing sample widgets](widgets.png) | ![Dark widget catalog showing sample widgets](widgets-dark.png) |

The widget catalog previews what users can add to iOS StandBy. The illustrated
full-screen clock runs while Widehour is open.

## Compact layouts

These iPhone SE captures use the largest accessibility text setting. Inspect the AM
label inside the Flip tile and the date between Hide and Save on Centre Court.

| Portrait · Flip | Landscape · Centre Court |
| --- | --- |
| <img src="compact/flip-large-text.png" width="200" alt="Large text and AM marker on the compact Flip clock"> | <img src="compact/centre-court-large-text.png" width="500" alt="Centre Court controls and date on the compact landscape screen"> |

## Debug trial

Only Debug builds launched with `-WidehourTrial` show these controls. The trial
places actions above the time. **Use clock** applies a preview, **Cancel** discards
it, and **Saved** manages independent copies. The first two images are from the
Pro Max. The last three show the SE layout.

| Clock actions | Saved designs | Compact Display |
| --- | --- | --- |
| ![Change clock, Saved, Focus, Display and More](trial/controls.png) | ![Current design and saved copies](trial/saved.png) | ![Night Line in the compact Display sheet](trial/compact-display.png) |

| Compact portrait | Compact landscape |
| --- | --- |
| <img src="trial/compact-portrait.png" width="200" alt="Six choices above the stacked time"> | <img src="trial/compact-landscape.png" width="500" alt="Six choices in the landscape preview strip"> |

## Source map

| Surface | Native implementation |
| --- | --- |
| Default controls and brightness | [WidehourClock.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/WidehourClock.swift) |
| Face selection and scene picker | [WidehourLook.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/WidehourLook.swift) |
| Numerals and illustrations | [WidehourScene.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/WidehourScene.swift) and [WidehourArtwork.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/WidehourArtwork.swift) |
| Motion switch and pause conditions | [AmbientMotion.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/AmbientMotion.swift) |
| Saved screens, editing and Focus | [ContentView.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/ContentView.swift) and [DashboardDetailView.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/DashboardDetailView.swift) |
| Widgets | [WidgetCatalogView.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/WidgetCatalogView.swift) |
| Opt-in controls | [TrialClock.swift](../../StandbyDeskDashboard/StandbyDeskDashboard/TrialClock.swift) |

## Capture details

The [UI tests](../../StandbyDeskDashboard/StandbyDeskDashboardUITests/StandbyDeskDashboardUITests.swift)
captured these screens from the app sources in [a08fb1a](https://github.com/deveshkakkar/standby-desk-dashboard/tree/a08fb1a)
on iOS 18.3.1 simulators using Xcode 26.6. The default device is iPhone 16 Pro Max.
Files under `compact/` and files named `trial/compact-*` use iPhone SE (3rd generation).

The tests use synthetic records and a mix of live and fixed times. Some interaction
frames include a tap indicator. PNGs are oriented upright and limited to 1,440 pixels
on their longest side. They are suitable for reviewing layout and visible states.
Use the [test guide](../testing.md) to check gestures, motion, persistence and
accessibility behavior. Still images cannot verify those behaviors or physical
StandBy placement.
