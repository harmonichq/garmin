# Extended boluses on the watch — design lock
Status: locked 2026-12-31 (harmonichq/harmonic-diabetes#324). It adds to [watch-app-one-screen.md](watch-app-one-screen.md), which holds for everything else.
Picture: `mockups/extended/final.png`.
Built screens: `docs/evidence/w10/all.png`.

## What it is for
Connor gives part of a bolus now and the rest over a time he sets, for a meal that comes in slowly. He sends it from the watch with one tap more than a bolus, and stops one that runs with one tap.

## The screens
- **Dose**, for Bolus only: a third row, Extended, "Off" each time. The three rows stand where Finish has its three. A tap turns it on at 50 % over 2 h, and the row then has the time.
- **The blue line** under the dose, "2.32 now, 2.32 later ›", is what goes out. A tap on it opens the next screen. Deliver is where it always is.
- **Extended**: the share now with its units, and the time with the units that come later, each between − and +. A tap is 10 % or 30 min. Done and Back go back to the dose.
- **Home**: the bar "Extended 1.20 U" over Bolus and Log carbs says what is to come. Its X stops it. Bolus still works.
- **Stopped**: what it gave in all. It closes by itself.

## Rules, as the phone's Bolus panel has them
- The share now is 0 to 90 %, and the time 30 min to 8 h.
- The part now is to the nearest hundredth and the rest is later. The pump gives nothing now, or 0.05 U and up, so a share that comes to 0.01 to 0.04 U is passed over.
- Extended is dark under 0.40 U, the pump's smallest, and while one runs.
- Not on Pre-bolus, Finish or Suggested bolus. Harmonic never suggests one.
- Whether one ran is settled when the phone's dose comes, and the dose keeps it. So nothing that arrives while he looks turns a dose he split into one given all at once.

## Choices made here (design)
- The split is on screen whenever Deliver can be tapped, so nothing goes out unseen. "Below 70", "No reading" and the reading's age show in that place until he turns Extended on. "Pump not connected" and "Limit 25 U" keep it, as they stop Deliver.
- Half hours are "2.5 h": "2 h 30 min" does not fit the row.
- Only the X acts on the bar. A tap on its words does nothing. The X takes no tap in the bar's first half second, and acts only on the bar he touched: the second of two quick taps on the X of a suggested bolus over it must not stop it, and a stop has no Undo.
- One bar at a time, in the phone's order: Carbs needed, a suggested bolus, a waiting pre-bolus, then this. To stop an extended bolus under another bar, he puts that one away first or stops it on the phone.
- There is no bar with the pump not connected, or from a saved state: its X could not stop anything. With no word from the pump it goes 15 minutes after its time, as on the phone.
- Canceling shows what was to come. Without the units from the pump, the end says "Bolus stopped". With no answer it is the shipped "Bolus may still be running", and Try again sends the stop again.
- The carbs keep their own mark in the first row. The drawing had a dot there.

## Said by Connor
- 2026-12-31: "im unsure on the watch, but I'd want to spec it out to see if it's too clunky".
- 2026-12-31, on the drawing, passed on by his coordinating session: "seen it, build it".
