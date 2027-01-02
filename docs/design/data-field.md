# Harmonic data field — design lock
Status: locked 2026-12-17 by Connor
Embodiment: greenfield (build)
Stack: Monkey C, drawn by hand (no component library; screen-grain review, no sync)
Frames: every data field cell of the Venu 4 45mm (`simulator.json`), on the 454x454 round screen
Button sizes: 0
Canvas: `mockups/field/field-chosen.png`, drawn by `mockups/draw5.py`

The activity data field that replaces CGM+ GB's. It follows the watch app's lock (`docs/design/watch-app.md`) for colours, type, the top light, the trace and the bans; this page says only what is different.

## Navigation
- None. The field has no touch or button actions. It shows in Garmin's activity data screens, wherever Connor places it.

## Screens
- Data field — owns: the reading and its trend arrow (what CGM+ GB showed), the reading's age, and, where the cell is large enough, the chart and insulin on board. Not here: bolus, carbs, hours, pump status.

## Size classes
Each cell is one of three classes. Sizes are px on the 454 screen; the number is Yantramanav regular, words Roboto regular, as on the watch app.
- Full screen (1 field, 454x454) — B. Number and arrow at 132 px; "3 min ago" under it at 31 px; the chart under that (about 351x84); insulin on board at 31 px under the chart, with the drop icon, in hundredths ("0.85 U on board").
- Half screen (2 fields, 454x225) — the number and arrow on top at 77 px, the chart under it using most of the half (about 346x112). No age line.
- Every smaller cell — A, the number alone: the reading and arrow as large as the cell holds, from Garmin's number sizes (132, 117, 87, 77, 59 px), sized for the widest reading so it never changes size with the state. The age line under it only when the cell still fits it at 31 px without shrinking the number by more than a quarter. As drawn: 3 fields middle 132; 4 fields row 117; 4 fields side 87 with age; 3 fields top and 4 fields corner 77 with age; 6 fields side 59 with age; 8 fields side and 8 fields top 59.
- Content sits in the widest rectangle the cell and the round edge leave, 10 px in from both. Cells the canvas does not draw (the bottom half, 3 fields C, 5 and 7 fields) take the same rule for their class: a 454-wide half is the half screen, anything smaller is A.

## States
- In range — white number, the arrow in the zone colour, blue top light.
- Low — red number and arrow, red top light.
- High — yellow number and arrow, yellow top light.
- Old reading (up to 30 minutes) — grey number and arrow, grey top light, amber age. Where the cell has no age line, a short amber age rides after the arrow ("18m"). The chart shows the locked trail: the last reading's dot, a dotted line, a ring at now.
- No reading (over 30 minutes) — amber "No reading" where the number goes, grey top light, at least 31 px; the chart and its trail stay; insulin on board stays on the full screen.

## Interaction map
- None.

## Glossary
- Reading — the latest Dexcom glucose, mg/dL, as the watch app gets it from the phone.
- Insulin on board — as the watch app shows it, in hundredths.

## Served vocabulary
- Reading, trend arrow, reading age, chart — the same reading message from Harmonic on the phone that the watch app uses.
- Insulin on board — the same message.

## Allowed strings
- min ago
- No reading
- U on board
- m

## Tokens
- Source: `docs/design/watch-app.md` Tokens, from Harmonic's `frontend/ui/tokens.css`.
- Top light: blue #4F86D6 at 50%, red #E0483A at 62%, yellow #B98A1E at 50%, grey #5C6470 at 40%, a radial light from above the cell, inside the cell only.

## Bans
- Every ban in `docs/design/watch-app.md`.
- No text under 31 px. When a line does not fit, cut it; never shrink it.
- No bolus dots, target labels or hours on the field's chart.
- No chart in any cell smaller than the half screen.

## Approved screens
- Data field, all ten drawn cells, in range, low, high, old reading, no reading — `mockups/field/field-chosen.png` — locked 2026-12-17

## Amendments
- 2026-12-17 Connor, on what CGM+ GB's field shows: "his glucose and the trend arrow from Dexcom Share". That is the content to replace.
- 2026-12-17 Connor, round 1 (`mockups/field/compare.png`, `field-a.png`, `field-b.png`, `field-c.png`): A, the number alone, as the base.
- 2026-12-17 Connor, half screen: the number and arrow on top and a chart underneath, featured prominently, using most of the half. Picture: `mockups/field/field-a-half.png`.
- 2026-12-17 Connor, full screen: B's 1-field exactly as rendered (number, arrow, age, chart, insulin on board). Every smaller size: A.
- 2026-12-17 Connor, on `mockups/field/field-chosen.png` as drawn: "Locked".
- 2027-01-02 Connor, on the top light: "the data field's blue fuzzy glow should show only in the full-screen layout. Every smaller layout (half, quarter, eighth slots on exercise screens) sits on a black background, so a small blue-tinged block among black fields looks wrong. Draw those on plain black." The top light, in every state's colour, is the full screen's only; every smaller cell is plain black. Pictures: `docs/evidence/field-glow/before-after.png`.
- 2027-01-02 Connor, on the full screen during a workout: "it takes a dang minute to get there when I go to swipe to it. Like it lags my entire workout." The chart is the home screen's plain line, on the full and half screens: no glow under it, no shading. The rest shows as before. Times: `docs/performance.md`, fact 26. Pictures: `docs/evidence/field-speed/before-after.png`.
