# Widehour · Native clock rendering

Start with `START-HERE.md` for scope and `FEATURES.md` for control states. Work in the current SwiftUI checkout on its active branch. Inspect the local changes before editing, preserve uncommitted work and keep all project identifiers intact. Leave the implementation local.

## Read the reference

`Widehour-Collection.png` shows the visual family. Compare the resting native display with the six files in `Screens/`. The fixture is Friday, December 18, 2026 at 10:21 AM in the display’s time zone. `Crossing-One-Hour.mp4` compresses 10:00 through 11:00 into 18.75 seconds and holds briefly at 10:21. The native scene steps once per minute. Keep the movie, screenshots and JavaScript out of the app target.

Use **Crossing in Cobalt** on a clean install. Preserve returning users’ selections and the appearance of every saved design, including earlier Minimal, Flip and Rolling versions. New styles can use optional preset identifiers. Verify that older records still decode wherever the app or extension consumes them.

## One renderer for every size

The digits should be the first thing someone sees across a room. Their reflection carries the design into the water. The small ferry is a minute marker. Keep the resting scene free of branding and permanent controls. At ordinary text sizes, revealing or hiding controls leaves the time, waterline and horizon in identical positions. Anchor the face to the whole canvas and place interactive elements within safe areas. Allow reflow for accessibility sizes.

- `Source/clock.js` defines the composition. `Source/geometry.json` contains the ten digit paths, widths, left offsets, palette values and labels. The generated `Source/WidehourNumeral.swift` provides a SwiftUI Shape. Build and inspect it in Xcode. Apply even-odd fill so the openings of 0, 4, 6, 8 and 9 stay clear. Follow `pair()` for optical spacing around 1.
- Use one timestamp and the selected time zone for the displayed time, date, day period, ferry and previews. Respect 12/24-hour format and use native localized digits when appropriate. Preserve AM or PM in 12-hour mode even if the date is hidden. Keep optional seconds separate from the minute-driven scene.
- Use the bundled DM Mono regular for secondary text if suitable, or use a native monospaced face. Include `Source/OFL.txt` if distributing the font. Keep the complete time as one accessible value. Exclude decorative layers, reflected digits and neighboring minutes from VoiceOver.

## Crossing

Let `w` and `h` be the full drawing area. Use portrait when `h > 1.18 × w`. Round the waterline `L` to the nearest rendering pixel. Use a consistent drawing coordinate system for all layers.

| Measurement | Landscape | Portrait |
| --- | --- | --- |
| Scale s | min(w / 940, h / 440) | w / 420 |
| Waterline L | 0.674 × h | 0.697 × h |
| Digit slot width D | 157 × s | min(0.355 × w, 0.196 × h) |
| Digit height H | 210 × s | min(0.505 × w, 0.246 × h) |
| Digit centers along y | L − 0.541 × H | Hours at L − 1.605 × H, minutes at L − 0.55 × H |
| Gap within each pair | 0.073 × D | 0.081 × D |
| Ferry baseline | L + 0.256 × (h − L) | L + 0.195 × (h − L) |
| Ferry drawing scale | 0.61 × s | 0.455 × s |

1. Draw the sky and seeded stars. Place the large numerals above the water. In landscape, center the entire time including the colon and allow for a single-digit hour. In portrait, center each pair independently. The portrait date line sits at `L − 2.105 × H − 0.054 × h`. Follow `crossing()` for the landscape header. If a native header supplies the text, use the equivalent of `externalHeader` to suppress the built-in one.
2. Draw the ridge and shore in front of the bottom edge of the numerals. Check the feet of 2 and 5 and the distinction between 0 and 8. Preserve enough of each shape to read it at thumbnail size.
3. Generate the reflection from the current digits and shore. Use an offscreen drawing pass above the waterline. Sample progressively higher horizontal strips as their destination moves down the water. Match the seeded offsets, gaps, opacity falloff and glints in `crossing()`. Keep UI controls and popovers out of this pass. Reuse the result until its source changes.
4. Draw the wake, lights and small vessel. For minute m, set p to m / 60 on even displayed hours and (60 − m) / 60 on odd hours. Set the horizontal center to `w × (0.115 + 0.77 × p)`. Mirror the hull and wake on the return trip. At 10:21 the center is 38.45% across. Finish with the near bank.
5. Cache the static artwork. Invalidate when the minute, date, size, selected appearance, settings, locale or time zone changes and reconcile when returning to the foreground. Retain burn-in protection. Avoid a continuous animation loop. The scene needs no location or timetable access.

The optional Cobalt layers in `Layers/` are aligned at 1960 × 904 in landscape and 904 × 1960 in portrait. The isolated 880 × 296 ferry was exported at 8× drawing scale around (440, 270). Position that anchor at the calculated center and baseline and scale the image by the table’s ferry scale divided by eight. Use the full procedural reference for different aspect ratios and palettes. Scale the scene and type independently.

## Focus on Crossing

When the user opens the shared timer on Cobalt, the same scene can carry the remaining time. Replace the main digits with minutes and seconds. In the reference, `options.focus` accepts a value such as `"24:46"` and `externalHeader: true` leaves room for phase and round. Use ice for minutes and warm light for seconds. Reflect the displayed countdown while the ferry continues to follow wall time. Derive the countdown from the existing session. Refresh changed digits and their reflection once per displayed second while running. Keep the paused value fixed. Never truncate a longer supported duration to fit a four-digit fixture.

Opening a paused timer leaves it paused. Only an explicit Resume action restarts it. On return, restore the user’s clock and show the exact shared value in the revealed Focus action. Saving an appearance must leave the session and its deadline untouched.

## Flip and Rolling

**Flip.** Use one hinged plate for hours and one for minutes. Stack them in portrait and place them side by side in landscape. Keep the continuous seam, two pivots and subtle tonal difference between the halves. Flare uses orange minutes. Animate only the changed units and respect Reduce Motion.

**Rolling.** Keep the hour fixed. Align the active minute, colon and pointer on the same center line. Compress and dim surrounding minutes as they move away. Wrap neighbors through 59 and 00. Use position and size as well as color to identify the active row. Preserve existing seconds and adjacent-minute preferences.

## Integrate and verify

Resolve names against the working copy. Earlier builds had separate preview and display paths in `DeskScreenCanvas` in `DashboardDetailView.swift`. Check for a fixed 380 × 220 preview override. Use shared geometry for the live clock, editor, saved thumbnails and full screen. Inspect quick preferences in `AppRootView.swift` and serialized style and theme values in `DashboardTemplateKind.swift`. Keep quick preferences separate from saved records. Preserve the launch and Edit actions in `ContentView.swift`, along with brightness, reset, exit and Focus behavior in `ForegroundDeskScreenView`.

- Capture 10:21 in both orientations on compact and large phones. Compare against the supplied stills and check controls shown and hidden. Include an editor preview and saved thumbnail. Inject fixed time in tests only.
- Check 1:11, 8:08, noon, midnight and 23:59 → 00:00 in both time formats. At 10:00, 10:21, 10:59, 11:00 and 11:01 the ferry centers should be approximately 11.50%, 38.45%, 87.22%, 88.50% and 87.22%. Verify reversal, current reflected digits and no stale frame after rotation, time-zone changes or foregrounding.
- Verify first use, returning state, dimming and reset, pause and deliberate resume. Reopen an existing Minimal · Sunset design after changing the live clock. Test larger type, VoiceOver, Reduce Motion and increased contrast. Inspect idle redraw frequency. Report device-only battery, heat and overnight checks separately from simulator results.

## Rebuild the visual reference

Run these commands from a copy of `Source/` with Node and `@napi-rs/canvas` available. The first command writes the stills, layers, collection and geometry file. The optional second command needs FFmpeg with libx264 and replaces the movie. Neither command builds the Swift code.

```sh
node exports.cjs
node exports.cjs movie
```
