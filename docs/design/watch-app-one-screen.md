# Harmonic watch app, one screen — design lock
Status: locked 2026-12-23, built (#39). It replaces the app's screens in [watch-app.md](watch-app.md), which still holds for the glance and the tokens.
Built screens: `docs/evidence/w7/all.png`.
Picture: `mockups/one-screen/final.png`.
How it is designed: `docs/design/process.md` in harmonichq/harmonic-diabetes. This is a "full" change: a screen that changes its shape.
Mockup: `python3 mockups/redesign.py`, then open `bin/redesign/index.html`. Every reading in it is made up; this repo's rule on pictures comes before the process's step on real data.

## What it is for
Connor looks at his wrist and decides whether to bolus, eat or do nothing. That needs the reading and which way it is going, where it is forecast to go, the insulin and carbs still working, and anything Harmonic asks of him.

## The screens
- **Home:** three groups. What is in him now: the reading, arrow and age, carbs and insulin on board, the last bolus. Where it is going: the chart, the forecast and its lowest point. What he can do: Bolus and Log carbs, with anything asked of him just above them. There is one screen, so no pages, swiping or dots.
- **Carbs keypad**, for a bolus, a Finish and Log carbs. Pre-bolus stands on it until a number is typed.
- **Dose:** what the dose is made of, the dose, − and +, Deliver. The same screen for Bolus, Pre-bolus, Finish and Suggested.
- **Suggested bolus**, on that screen, says why in the phone's words: Lowest and Target, names, numbers and units each in a column, and under the dose "of 0.64 U needed". An adjusted dose keeps it: "+0.10, of 0.64 U needed".
- **Carbs needed** has the same screen in grams: Low in (or Now, when he is low), Lowest, the grams, − and + by 1 g, Log carbs. Nothing stands under the grams until he adjusts them. A tap on the grams opens the keypad.
- **Notification:** the phone's own, copied by Garmin Connect, so it stays in the watch's Notification Center. Garmin draws it. A suggested bolus has Deliver, Open and Dismiss; Carbs needed has Open and Dismiss. Open goes to the amount, after Garmin's prompt; nothing is sent or logged by it. (Changed 2026-12-25, #42. Until then the app posted its own, with Open and Dismiss.)
- **Units keypad:** the dose typed.
- **Waiting and result screens**, as shipped, in one set of positions.

- **Extended boluses** (added 2026-12-31): a third row on Bolus, a screen for the share and the time, and a bar on Home that stops one. See [extended-bolus.md](extended-bolus.md).

## What the shipped screens show and do
| Shipped | Here |
| --- | --- |
| Bolus dots on the line | Dropped with the redesign of the home screen: beside the forecast's dots they were read as forecast. Connor was told older ones are not shown |
| Reading, arrow, age; low, high, old, no reading | Kept |
| Chart, target lines, trail to now when old | Kept. Shorter |
| Tap the chart for 1, 3, 6, 12 and 24 hours | Kept. The row of hours is now one label on the chart |
| Insulin on board | Kept, beside the reading. Carbs on board is new |
| Last bolus and time since | Kept, in the shipped words, under insulin on board |
| Actions, the second screen, and the page dots | Gone: "One screen" |
| Bolus, Log carbs, Finish, Cancel bolus, Check again | Kept, as one size of button. The words are Cancel and Check, to fit (design) |
| Pre-bolus | Moved onto the Bolus keypad |
| X on a waiting pre-bolus, Pre-bolus ended, Undo | Kept. The X is on "Pre-bolus waiting", over the buttons |
| − and + by 0.01 U | 0.10 U, and the dose can be typed |
| "45 g, Pre-bolus −3.08" | One line each for carbs, Correction and the pre-bolus |
| Spinner while the phone works out a dose; back to the keypad with no answer | Kept |
| Sending, Sent, Not sent, No answer, Checking, Canceling, Canceled, Cancel with no answer, Logging, Logged, Not logged | Kept |
| Pump not connected: Bolus dark | Kept. Insulin and carbs on board are hidden, and the message takes the last bolus's line |
| Pressed look | Kept, not drawn |
| Glance | Not changed |

New: the forecast and its lowest point, Suggested bolus, Carbs needed, the typed dose, Correction off, carbs on board.

## Rules carried from the phone, already decided by Connor there
- Correction is blood sugar and on board together, and is on each time the screen opens. With no reading it is off and takes no tap.
- Below 70 with Correction off, a red line says how much was not taken off.
- A typed dose stays his when Correction changes.
- Finish takes off the pre-bolus's part below target, not the whole pre-bolus: Correction already counts the rest as on board. An earlier drawing here showed −3.08; that was wrong.
- No suggested bolus while a bolus runs, a pre-bolus waits, the pump is not connected or the reading is old. Carbs needed is never held back by a bolus.
- The forecast is two lines: the pump's to 30 minutes, solid and blue with dots at 15 and 30, then Harmonic's, dashed, to two hours. None at 12 and 24 hours.
- No forecast while a bolus runs or has no answer, or a pre-bolus waits: the phone pauses it then. The word "Paused" is not used here, because beside a running bolus it reads as the bolus paused (design).
- No pre-bolus without a reading. At or below its target the dose is 0.00 and Deliver is dark.
- Once the reading is old, insulin on board stays, as shipped, and carbs on board show "–", as on the phone.
- A pre-bolus canceled part way still waits for its meal. Finish takes off no more than the insulin still on board, so what was not given is not counted.
- Deliver, Log carbs on Carbs needed, and Try again after Not sent, take no tap in their screen's first half second.

## Choices made here (design)
- One line under the dose says what is wrong with what it rests on: Pump not connected, Below 70, No reading, Reading 18 min ago, Limit 25 U. Otherwise it gives the change he made, what is needed on Suggested bolus, or nothing. Only two stop Deliver: the pump, and Limit 25 U until he changes the dose, because that many carbs is probably a slip. For the rest, he decides.
- Units over 25 show in red as typed, and Done is dark, so a missed decimal point is seen.
- Weight on the home screen is size and brightness, because the font has one weight: the reading, then the values and the lowest number, then units, names, ages and the last bolus in grey.
- Lowest stands under the 70 line, or above the forecast when he is below 70. Boluses are not marked on the chart: the last one is written out.
- Log is dark at 0 g. With no dose from the phone, the keypad says No answer.
- "Delivering 4.50 U", "4.50 U, no answer" or "Pump not connected" takes the last bolus's line, so nothing asked of him can hide it.
- The insulin and carbs keep their place whatever the reading.
- The light at the top follows the reading on the home screen only. Every other screen is lit blue (Connor, at the lock).

## Stories
Eat a meal · Change the dose · Pre-bolus, then eat · Suggested bolus · Heading low · Low, and eating · Log a snack · Stop a bolus · Bolus notification · Carbs notification · Not sent · No answer · Cancel, no answer · Not logged · No quote. Each can be tapped from start to end in the mockup.

## Directions
Two were drawn: one screen, and two screens that follow the finger. Connor chose one.

## Said by Connor
- 2026-12-23, on moving the page dots: "no don't move the dots up".
- 2026-12-23, on the scope: "you can design based on new requirements, you don't have to simply tack and slap and adjust".
- 2026-12-23, on what to add: "being able to see the forecast feature would be nice. And the like suggested boluses and stuff, maybe? I don't know."
- 2026-12-23, of the two directions: "One screen".
- 2026-12-23, on Correction as first drawn: "looks Jank"; on Correction as a button: "now looks like a giant button. I feel like the our elements here are all over the place".
- 2026-12-23, on Cancel and Check again: "some of these buttons are too big and [...] they don't all match in terms of like icons and placements, centering of text".
- 2026-12-23, on one set of parts: "This looks pretty good to me, but I'd like to take all of the screens here and the stories that they tell and run them through the design process".
- 2026-12-23, on the forecast drawn as one grey line: "Why did you drop the pump forecast blue? how we have like two different forecast lines." It was a review finding, taken by mistake against the phone's lock. Both lines are back.
- 2026-12-23, on bolus dots beside the forecast's: "now the bolus dot [...] looks like a forecast dot". A bolus is now a drop, off the line.
- 2026-12-23, on dropping the last bolus: "I need to be able to see the last bolus. I don't care. We could shrink it. Maybe we shrink the bolus and lock carbs buttons and text slightly. Make room for it." The buttons went from 90 to 72 px tall and their icons are smaller; the chart is 20 px shorter. Their words stay 31 px, the smallest size allowed.
- 2026-12-23, on that version: "It's gotten a little messy and crowded, don't you think? Is it time to take all this information and consider a fresh design on this page". Two new homes were drawn: A, the facts in a row under the chart; B, insulin and carbs beside the reading.
- 2026-12-23, on those two: "also consider topography weighting and proximity. So like the bolus and log card buttons are weird [...] they're too tall [...] the most recent bolus is bright white, just like the the lowest [...] I'm leaning towards B though". B was redrawn: grouped, weighted, and with two short buttons.
- 2026-12-23, on that home screen: "Looks good."
- 2026-12-23: "I think the suggested screens should include a little bit more detail as to why they're suggesting those numbers." The reasons are the figures the phone's Forecast page already shows, in its words. The made-up numbers now follow the phone's rules, so Carbs needed is 5 g, not 15 g.
- 2026-12-23, asked "should the alert on your wrist come from the watch app instead of being copied from your phone?", with the few more taps to deliver named: "Yeah."
- 2026-12-23, shown which words were the phone's and which were made up for the watch ("To 110", "half of", "to reach 70"): "Use the phone's words".
- 2026-12-23, on "less 0.95 acting" as a line of its own under Target: "the less.95 acting is in a weird spot". It is now a row like the others: Acting, 0.95 U.
- 2026-12-23: "we need units, milligrams per deciliter, units of insulin". The dose has its U inside the box, in place of "units" under it, and Lowest, Target, Now and the pre-bolus line have mg/dL, all in grey. The home screen and the rows a Bolus is made of stay without (design): there is no room at 31 px.
- 2026-12-23, on that: "a little crowded these days, I would say, and all numbers ought to align, right?" Acting is gone, as what is needed already has it taken off (design). The numbers end in one column and the units start in the next, here and on Carbs needed.
- 2026-12-23, on Suggested bolus and Carbs needed without Acting: "Looks good I don't need to see acting, yeah".
- 2026-12-23, asked "Is the whole design locked, with the glow as it is?", told that the light follows the reading on the home screen and is blue on the rest: "Locked".
- 2026-12-29, after the phone's forecast line was cleaned up (harmonichq/harmonic-diabetes#421): "get thew atch the same fix please". The first dash now starts at the edge of the 30 minute dot, and each was drawn as one straight piece. The phone still sends whole mg/dL: sent in tenths, the simulator drew the same picture, because it draws to the nearest whole pixel and 1 mg/dL is under one.
- 2026-12-29, on that: "still kinda weirdly wobbly?" Each dash was straight, but tilted by a pixel against the next. The dashes now run along straight stretches: a point within a pixel of one is passed over, so only Lowest and a real turn bend the line. On the 1 and 3 hour charts: "specifically look at sets 1 and 2". From the 30 minute dot to Lowest's ring a gentle fall is now one straight slope. The lengths of the dashes and gaps, the dots and Lowest's ring are as they were.

## Reviews
Two reviewers, 2026-12-23. The scores of each round are in the table; order: flow, hierarchy, type, alignment, controls, drill-downs, chart, wording.

| Round | Design reviewer | Newcomer |
| --- | --- | --- |
| 1 | 7 8 8 8 7 8 6 7 | 8 7 8 8 8 6 7 7 |
| 2, after the fixes | 8 9 8 8 8 8 8 9 | 8 7 8 7 7 6 7 8 |

Changed after round 2 and not scored again: the last bolus, with shorter buttons and chart; no hidden X while the pump is away or a bolus has no answer; insulin on board back on an old reading; Limit 25 U tested on the whole dose, with Deliver dark; the hours label moved clear of a high reading.

Left, and why:
- A second confirmation for a large dose: the shipped app sends in one tap, and Connor has not asked for one.
- "Below 70, 2.21 U not taken off" and "Try again": the phone's locked words, and the shipped ones.
- The glucose in the dose screen's title: the line under the dose already speaks up when the reading is low, old or missing.
- A red arrow when heading low: the arrow follows the reading; Lowest and Carbs needed are red.
- The forecast missing beside a running bolus or a waiting pre-bolus is not explained on the chart.
- Nothing shows that the chart, the dose or a swipe back can be used. The chart's tap and the swipe are as shipped.

### The home screen, drawn again
Two fresh reviewers, 2026-12-23. The design reviewer: flow 8, hierarchy 8, type 8, alignment 6, controls 7, chart 6, wording 8, calm 7. The newcomer, given no explanation: hierarchy 6, grouping 4, alignment 5, type 6, controls 6, chart 5, wording 5.

Fixed after these scores and not scored again: insulin moved next to the last bolus, where 12.60 U is not cut; the facts no longer move with the reading; Lowest is clear of a low reading; the X no longer takes a tap on the words beside it; more space around the chart; no stray dash with no reading; both ages are written the same way.

Left: the chart is flatter while something is asked of him; "Log carbs" has less room in its button than "Bolus", because the two are one size; on board is not named, as the marks are the phone's.

### The notification, tried in the Connect IQ simulator
This was for the app's own notification, which #42 took away.
2026-12-23, SDK 9.3.1, a throwaway app that is not in this repo.
- The closed app posted a notification from its background event.
- Open on it was kept, and the app got the kind and the amount when it started, so it can open on the dose. With the app already open it gets them at once.
- The simulator did not start the closed app by itself after Open; the app was started by hand. Garmin's guide says `onStart` is then given the choice.
- The first view has only the title, so the amount belongs in the title. With a body, the subtitle is not shown.
- Not tried: a message from the phone as the event that posts it (a timer event was used), and a real watch.
- Needs the Notifications permission, which the app does not have.
- The phone's own notification already carries Deliver and Dismiss, and is written to be mirrored to the watch by Garmin Connect. With both, one suggestion would buzz twice. The watch app's takes its place on the watch (Connor, below the stories), so the phone's must stop being copied there; how is for the phone's build.

### The reasons and Carbs needed
Two fresh reviewers, 2026-12-23. The design reviewer: flow 8, hierarchy 8, type 7, alignment 8, controls 7, wording 6, calm 8. The newcomer, given no explanation: hierarchy 7, grouping 7, alignment 8, type 8, controls 7, wording 4.

Fixed after these scores and not scored again: the figures agree with each other; the made-up last bolus agrees with it; what is needed stays after a dose is adjusted; a double tap cannot log carbs; titles are clear of the round edge; Lowest is clear of its ring on the home screen.

Left, by using the phone's words: the screen does not say why the dose is less than what is needed, nor what the grams are meant to reach. Left: no reading or age on the Suggested screen; carbs have no upper limit but three digits. The phone must send the needed amount and the target.

## Decided at the build (design)
Not covered by the lock, and not yet seen by Connor.
- What was asked is over by the time he answers: Not sent or Not logged stands with no Try again, because the same request cannot succeed. He swipes back. The same goes for Not sent after Check on the home screen: the watch no longer knows whether it was a suggested bolus, a pre-bolus or a Finish.
- Opened on a saved state, the app shows its facts for up to 20 seconds, or until the phone cannot be reached, before it says Pump not connected. Bolus and Deliver are dark until the phone answers.
- With a phone from before harmonichq/harmonic-diabetes#316 there is no Correction row, forecast or anything asked, and carbs on board show "–".
- Open on a notification goes to what stands now, with today's amount. With nothing standing it goes to the home screen.

Changed on 2026-12-25 (#42), after Connor found that the app's notification was gone later and showed Open, Dismiss, Dismiss:
- The app posts no notification and does not vibrate. The phone's is copied to the watch in its place, with Open added.
- In the simulator the app's own closed after 30 seconds, and Garmin added a Dismiss to it. Garmin's API has no option for either.
- The simulator has no Notification Center and cannot open the app from the phone, so the new one is only proven on the watch.

Changed on 2026-12-23, after Connor saw the build (passed on by the coordinator):
- The app's icon is the phone app's: its dark H on light blue. Connor called the white "+g" ugly.
- The arrow, tick, cross, clock, minus and plus have lines of one even width. Connor did not like that they looked like dots joined by lines. `tools/marks.py` draws them.

Changed on 2026-12-29 (harmonichq/harmonic-diabetes#427, locked by Connor: "Locked"). The page is `docs/design/candy.md` there:
- Log carbs opens on his default candy: how many, its name under that, and "Log 11 g" on the bar. A tap at the top opens the watch's own list of his candies and Grams, with a tick on the one chosen. Logged says "12 Skittles".
- With no candies from the phone it is as it was. Pictures: `docs/evidence/w8`.

Changed on 2026-12-30 (harmonichq/harmonic-diabetes#430, locked by Connor). The page is `docs/design/watch-meal.md` there:
- A microphone under the home screen's two buttons, when the phone can listen. He says a meal, and its screen shows the foods, their carbs and the total, with Bolus and Log carbs. Either one saves the meal first. Bolus then opens the shipped dose, and Back from that goes to the meal.
- With nothing about it from the phone the home screen is as it was. Pictures: `docs/evidence/w9`.

## What the build needed first
The notification lines here are from before #42.
- From the phone, new in the watch's messages: the forecast's two lines and its lowest point, carbs on board, the suggested bolus with what is needed and the target, Carbs needed with Low in, and what a dose is made of (carbs, Correction, pre-bolus).
- The phone must stop its own suggestion notifications being copied to the watch.
- On the watch: the Notifications permission, and the background listener posting the notification.
- In the simulator, a message from the phone posted the notification and Open went to the dose (2026-12-23, in a throwaway copy, because the simulator unloads a closed app). To check on the real watch: the same with the app really closed.
