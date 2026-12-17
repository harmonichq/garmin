# Harmonic on phone and watch: system spec

2026-12-16. The design pages decide what screens look like: `docs/design/watch-app.md` here, and `docs/design/harmonic-app.md` in `harmonichq/android`. This page decides how the parts fit, the order of work, and what Connor tests himself.

## What it replaces
One Android app named Harmonic, built from the ControlX2 fork, replaces the Harmonic website, Tandem's t:slim app and ControlX2. One Garmin watch app, with its glance and a data field, replaces CGM+ GB. Upstream ControlX2 fixes must still merge, so new work goes in new files and modules where it can.

## Repos
- `harmonichq/android`: the phone app, a fork of ControlX2. `docs/HARMONIC.md` there says how fixes move both ways.
- `harmonichq/garmin`: the watch app, glance and data field. This repo.
- `harmonichq/harmonic`: the engine and today's website.

## Parts
- Phone app: holds the pump connection, reads Dexcom, works out doses, stores the data, runs Harmonic's engine, and answers the watch.
- Watch app: shows what the phone last sent, and asks the phone to act. It never works out a dose and never talks to the pump.
- Watch face: shows glucose from the watch app's published value; touch and hold opens the app.
- Harmonic's engine: stays Python, in Harmonic's own repo, and runs on the phone when the app is opened. Screens show the last results with their age while new ones are worked out.

## Where data comes from
- Glucose: Dexcom Share, read by the phone app over the internet, never the pump. Share is the only source (Connor, 2026-12-16: "Share only"). Dexcom's own app stays on the phone, because it reads the sensor and uploads to Share. With no internet, readings stop and show as old, then fill in when it returns.
- Insulin on board, boluses, basal, profile, alerts: the pump, through PumpX2. Printed as the pump reports them.
- Carbs without a bolus: stored on the phone and fed to the engine as its carb log.

- Harmonic's engine today reads history downloaded from Tandem Source. On the phone it will read the pump's own history and Dexcom Share instead. A9 must show that both give the same results before the website is turned off.
- Share keeps 24 hours. A longer stretch without internet leaves a hole in the glucose history that Share cannot fill.

## Apps that must stay on the phone
- Dexcom's app: reads the sensor, uploads to Share, and sounds Dexcom's alarms. Harmonic has no glucose alarms.
- Garmin Connect: carries messages between the phone and the watch.

## Phone and watch messages
Every message carries `v` (1) and `type`. Times are Unix seconds.

Phone to watch:
- `state`: `now`, `readings` (list of time and mg/dL), `trend`, `iob`, `boluses` (list of time and units), `pump` (connected or not), `bolus` (the current request's `id`, `units` and `outcome`, or absent).
- `quote`: `id`, `units`, for the carbs asked about.
- `result`: `id`, `outcome`, and `delivered` when the pump reports it.

Watch to phone, each with a new random `id` and `sentAt`:
- `refresh`
- `quote`: `carbs`
- `bolus`: `units`, `carbs`
- `cancel`: `bolusId`
- `check`: `bolusId`
- `carbs`: `grams`

Outcomes: `sending`, `sent`, `notSent`, `noAnswer`, `canceling`, `canceled`, `cancelNoAnswer`, `logged`, `notLogged`.

Rules:
1. The phone remembers every `id`. The same `id` again returns the remembered outcome and does nothing else, so one request can never deliver twice.
2. A `bolus` or `cancel` that arrives more than 60 seconds after `sentAt` is not acted on. A late `bolus` answers `notSent`.
3. `check` only reads. It never sends a bolus.
4. The phone writes the `id` to storage before it asks the pump, so a restart cannot lose track of a request.
5. `sent` means the pump accepted the bolus. Anything uncertain is `noAnswer`.
6. A bolus from the watch needs no tap on the phone and has no unit limit beyond the pump's own. This is decided.

## Work, in order
Watch tickets (W) live in this repo and phone tickets (A) in `harmonichq/android`. Each row becomes one ticket and one pull request.

| # | Ticket | Needs | Connor tests |
| --- | --- | --- | --- |
| W1 | Watch screens, with made-up readings | nothing | Look and tap on the real watch |
| W2 | Glance | W1 | Look on the real watch |
| W3 | Watch side of the messages | W1 | With A6 |
| W4 | Glucose for the watch face, and touch and hold | W3 | On the watch, replacing CGM+ GB's value |
| W5 | Activity data field (needs a design step with Connor) | W3 | On the ice |
| A1 | Harmonic name, look, five tabs, picture tests | nothing | None |
| A2 | Read Dexcom Share on the phone | nothing | Leave it running for a day with the phone in normal use |
| A3 | Now, every state | A1, A2 | Look |
| A4 | Bolus and Log carbs panels, every state | A1 | Look |
| A5 | Request ids, late requests, check and cancel | A1 | One small real bolus, one cancel, one with the pump out of range |
| A6 | Phone side of the messages | A2, A5 | One small real bolus from the watch |
| A7 | Connection and bolus notifications | A3, A5 | Look; cancel from the notification |
| A8 | Engine on the phone: time and battery test first | nothing | Battery over a day |
| A9 | Harmonic's data on the phone, with his history moved over | A8 | Compare with the website |
| A10 | Day, with Lows, Rises and the date picker | A9 | Compare with the website |
| A11 | Insights | A9 | Compare with the website |
| A12 | Overview | A9 | Compare with the website |
| A13 | Pump, pairing and Settings | A1 | Pair his pump |
| A15 | Turn on uploads to Tandem Source, replacing the t:slim app's | A13 | One real upload, compared with Tandem Source |
| A14 | Switch over: turn off the website, remove the old apps | all | A week of normal use first |

## Testing
- Agents use emulators, the Connect IQ simulator, made-up data and a fake pump. They never install on Connor's phone or watch, never pair with or send anything to a real pump, and never read his real data.
- Each screen ticket shows its pictures beside the design page's, for every state the page lists.
- A pull request merges when its checks pass and a separate reviewer finds no bug against this page or the design page. The coordinator merges.
- Anything in the last column is a step for Connor, asked for once, with exact instructions, after that ticket is merged.

## Not decided
- What the data field looks like.
- If the on-phone engine fails its test, the home server is the fallback.

## Not in the first version
- Pump alerts as phone notifications ([ticket](https://github.com/harmonichq/android/issues/20)). They show on the Pump page and its badge.
