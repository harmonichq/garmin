# Harmonic on phone and watch: system spec

2026-12-16. The design pages decide what screens look like: `docs/design/watch-app.md` here, and `docs/design/harmonic-app.md` in `harmonichq/android`. This page decides how the parts fit, the order of work, and what Connor tests himself.

## What it replaces
One Android app named Harmonic, built from the ControlX2 fork, replaces the Harmonic website, Tandem's t:slim app and ControlX2. One Garmin watch app, with its glance and a data field, replaces CGM+ GB. Upstream ControlX2 fixes must still merge, so new work goes in new files and modules where it can.

## Repos
- `harmonichq/android`: the phone app, a fork of ControlX2. `docs/HARMONIC.md` there says how fixes move both ways.
- `harmonichq/garmin`: the watch app, glance and data field. This repo.
- `harmonichq/harmonic`: the engine and today's website.

## Parts
- Phone app: holds the pump connection, reads glucose, works out doses, stores the data, runs Harmonic's engine, and answers the watch.
- Watch app: shows what the phone last sent, and asks the phone to act. It never works out a dose and never talks to the pump.
- Watch face: shows glucose from the watch app's published value; touch and hold opens the app.
- Harmonic's engine: stays Python, in Harmonic's own repo, and runs on the phone when the app is opened. Screens show the last results with their age while new ones are worked out.

## Where data comes from
- Glucose: from the pump first, over the Bluetooth link the phone app already holds. The phone asks the pump for each reading just after it is due, and keeps the G6 and G7 readings in the pump's history. When the pump's reading is 2 minutes late, or the pump is not connected, the phone asks Dexcom Share over the internet, if signed in. A reading that arrives from both is kept once, the pump's copy winning. This replaced Share-only glucose (Connor, 2026-12-16: "Share only") on 2026-12-20: harmonichq/android `docs/adr/adr-124-glucose-sources.md`. With no internet, readings keep coming from the pump; Share's stop until it returns.
- Planned, not in the app yet: the phone's own Bluetooth link to the G7, used when the pump's reading is late and a sensor is paired, before Share (harmonichq/android#124, pieces 4a, 4b and 6; its screens are locked in harmonichq/android `docs/design/harmonic-app.md`, "Glucose sources"). The G7 keys it needs are added at build time and never committed. Share stays for now; removing it is a later ticket.
- Insulin on board, boluses, basal, profile, alerts: the pump, through PumpX2. Printed as the pump reports them.
- Carbs without a bolus: stored on the phone and fed to the engine as its carb log.

- Harmonic's engine today reads history downloaded from Tandem Source. On the phone it will read the pump's own history and the phone's glucose readings instead. A9 must show that both give the same results before the website is turned off.
- The phone takes pump history readings up to 24 hours old, and Share is thought to keep 24 hours. More than 24 hours without the pump connected, and without Share (no internet, not signed in, or no Dexcom app), leaves a hole in the glucose history that neither can fill.
- Dexcom's app is no longer needed for glucose. While it is installed it uploads to Share and sounds Dexcom's alarms. Without it, Share has no readings, so a reading the pump misses waits for the pump's history. Harmonic has no glucose alarms. Open risk: once the Dexcom app is uninstalled, the pump's own alerts are the only glucose alarms.

## Apps that must stay on the phone
- Garmin Connect: carries messages between the phone and the watch.

## Phone and watch messages
Every message carries `v` (2) and `type`. Times are Unix seconds. Units in `quote`, `bolus` and `state.bolus` are whole hundredths of a unit: 670 is 6.70 U. The phone's quote is rounded down to the hundredth. The watch shows and sends these units unchanged and steps them by one hundredth, so no number is rounded after the quote. − stops at 0.05 U, the pump's smallest bolus, and the phone answers a `bolus` under 5 hundredths `notSent`. `delivered`, `iob` and the units in `boluses` are in thousandths of a unit, exactly as the pump reports them: 1215 is 1.215 U. The watch shows them rounded to the nearest hundredth. Version 1 carried tenths; since 2026-12-17 (Connor: "insulin amounts are two decimal places, not 1") both sides send version 2 and ignore any other. Messages travel through Garmin Connect on the phone, as Connect IQ phone messages.

Phone to watch:
- `state`: `now`, `readings` (list of time and mg/dL), `trend`, `iob`, `boluses` (list of time and units), `pump` (connected or not), `bolus` (the current bolus's `id`, `units`, `carbs`, `outcome`, `running` while the pump is still delivering it, and `delivered` when the pump reports it, or absent). The phone stops sending `bolus` once the pump reports no bolus running; from then on the last-bolus line comes from `boluses`. `preBolus` (the waiting pre-bolus's `id`, `sentAt` and `units`, or absent) names a pre-bolus from Sent to pump until it is finished, ended or lapses 30 minutes after `sentAt`.
  `trend` is Dexcom's trend name; `"none"` means no trend, and the watch then draws no arrow, as for any name it does not know.
- `quote`: `id` (the request's), `units`, and the `carbs` asked about. A pre-bolus quote adds `kind` (`preBolus`), `target` (the phone's Pre-bolus target, mg/dL) and `belowTarget` (hundredths). A quote while a pre-bolus waits adds `kind` (`finish`), `preBolusId` and `preBolus`, the hundredths taken off for it; its `units` are already less that amount.
- `result`: `id` (the request's), `outcome`, `delivered` when the pump reports it, and the bolus's `carbs` when the request names a bolus.

Watch to phone, each with a new random `id` and `sentAt`:
- `refresh`
- `quote`: `carbs`, and `kind` (`preBolus`, with `carbs` 0) to ask for a pre-bolus.
- `bolus`: `units`, `carbs`. A pre-bolus adds `kind` (`preBolus`), `target` and `belowTarget` from its quote. A Finish adds `kind` (`finish`), `preBolusId` and `preBolus` from its quote.
- `endPreBolus`: `preBolusId` (the X)
- `undoEndPreBolus`: `preBolusId` (Undo after the X)
- `cancel`: `bolusId`
- `check`: `bolusId`
- `carbs`: `grams`

Pre-bolus (#31, the phone's pre-bolus from harmonichq/android#54):
- The phone works out every pre-bolus number with the same math as its Bolus panel: the dose, Below target and the Finish's Pre-bolus line. The watch only shows them.
- While `state.preBolus` names a pre-bolus, every carbs quote is a Finish, and a `bolus` named `finish` that the pump takes ends it. A `finish` whose `preBolusId` no longer names the waiting pre-bolus is sent as a plain bolus of its units.
- A pre-bolus quote with no usable reading (none, or over 30 minutes old) gets no answer, as a carbs quote with no quote; the watch goes back to Actions when its wait ends.
- `endPreBolus` and `undoEndPreBolus` have no answer; the next `state` shows them. The watch hides a pre-bolus it has ended until the state stops naming it or Undo sends it back, and hides any pre-bolus 30 minutes after its `sentAt`, so an old saved state cannot show one.
- A watch that predates these fields ignores them, so they stay in version 2.

One screen (#39, harmonichq/android#316). These fields and messages are for the one-screen watch app (`docs/design/watch-app-one-screen.md`). They stay in version 2, as each side ignores what it does not know:
- **What the other side can do is told by what it sends.** There is no version or list to compare. The watch offers a thing only when the phone has sent the field it stands on. The phone takes `alerts` from the watch as its word that it posts its own notifications. A field left out means there is none now, or the phone is older; the watch shows both the same way.
- Doses here are hundredths of a unit, as in `quote`. Glucose is mg/dL, carbs are whole grams, and times are Unix seconds. A glucose under 40 is sent as it is and shown as "<40".

New in `state`, each left out when there is none:
- `carbsOnBoard`: grams still to absorb. Left out when not known, or when the reading it was worked out from is over 10 minutes old.
- `forecast`: `from` (the time of the reading it starts at), `line` (24 glucose values, 5 minutes apart, the first 5 minutes after `from`), `lowest` (the forecast's lowest point) and `lowestIn` (minutes from `from` to it). The first 30 minutes of `line` are the pump's forecast, as on the phone's chart; there is no second list. Left out whenever the phone's Now shows no forecast: paused, no answer, or still working. The phone's Forecast on chart switch is for its own chart and does not leave it out.
- `suggestion`: `id` (this reading's amount), `run` (the back-to-back readings it belongs to), `from` (its reading's time), `units`, `needed`, `lowest`, `target`, and `quiet` (true while Control-IQ's Sleep holds its notification back; else left out). Left out whenever Now would not show the card: none, dismissed, an old reading, the pump not connected, a bolus going out or not answered, a pre-bolus waiting, Carbs needed up, or a tuning round running.
- `carbsNeeded`: `id`, `run`, `from`, `grams`, `lowest`, and `lowIn` (minutes until low; left out when not known). Left out whenever Now would not show it, except that a bolus going out does not hold it back.

New in `quote`, for a carbs quote, a Finish included. `units` keeps its meaning: the dose with Correction on, or for the carbs alone with no reading.
- `forCarbs`: the hundredths for the carbs.
- `bloodSugar`: the reading it used. `correction`: blood sugar and on board together, and it can be under 0. `unitsOff`: the dose with Correction off. All three are left out with no usable reading; Correction is then off and takes no tap.
- `preBolusOff`: a Finish's hundredths taken off with Correction off, beside `preBolus`.
- `notTakenOff`: with the reading under 70, how much more `unitsOff` is than `units`. Left out when 0, or from 70 up.
- The phone works out both doses in the one answer, so turning Correction on or off asks nothing and the watch adds nothing up. With no `forCarbs` (an older phone) the watch shows the carbs and the dose alone, with no Correction to tap.

New from the watch:
- `alerts` (true or false), on every message: whether the watch app posts its own notification for a `suggestion` and `carbsNeeded`.
- `bolus` adds `correction` (false) when Correction was off, for the phone's record. A Finish's `preBolus` is then the quote's `preBolusOff`. `units` may be any dose from 5 to 2500, typed or stepped; this is not new.
- `deliver`: `suggestionId` and `units`, a suggested bolus, as suggested or adjusted. Answered by `result` as a `bolus` is; its request `id` is the bolus's id for `check`, `cancel` and `state.bolus`. It is a type of its own, not a `kind` of `bolus`, so a phone that does not know it sends nothing.
- `logNeeded`: `carbsNeededId` and `grams`, Log carbs on Carbs needed, as asked or adjusted. Answered `logged` or `notLogged`.
- `dismiss`: `kind` (`suggestion` or `carbsNeeded`) and `run`. It has no answer; the next `state` shows it.

Rules for these:
- **The phone decides.** `deliver` is sent only while its `suggestionId` is the live one by the phone's own rules for Deliver on Now: not replaced, not dismissed, its reading not over 10 minutes old, and a bolus may be sent now. Otherwise it answers `notSent` and sends nothing. `logNeeded` is logged only while its `carbsNeededId` is the live one, not dismissed and not old; otherwise it answers `notLogged` and logs nothing. Rules 1 to 5 below hold for both, the 60 seconds included.
- A new reading gives a new `id`, about every 5 minutes. While the amount is on screen, the watch takes the new `id` only when it is the same `run` and the same `units` (or `grams`), so what he sees is always what the phone has live. When the amount has changed, the screen keeps what it showed, and Deliver or Log carbs is answered `notSent` or `notLogged`.
- Try again after such an answer sends again only if the state still names that `id`. If the state names another, it opens that one; if none, it goes home. An old amount is never sent twice.
- `dismiss` names the `run`, not the `id`, so a reading that arrives as he taps does not undo it. The phone dismisses what is live now if it is of that `run`, and does nothing otherwise. The watch hides that `run` at once.
- The watch hides a `forecast`, `suggestion` or `carbsNeeded` once its `from` is over 10 minutes old, by its own clock, so a saved state cannot show an old one. From a saved state, Deliver is dark until the phone answers, as Bolus is (rule 14).

Notifications, one buzz for each:
- With the app closed, the watch posts one notification for each new `run` it has not posted, unless `quiet`; one that was quiet is posted when `quiet` goes. With the app open it vibrates once instead. Open shows what the last state names then, and sends nothing; with nothing standing it goes home.
- The phone sends `state` as soon as a `suggestion` or `carbsNeeded` starts, changes or ends, or a `forecast` or `carbsOnBoard` changes. A start, a change of `quiet` and an end go out whether or not the watch app is open.
- The phone keeps the last `alerts` it heard, over restarts. While it is true, the phone's own suggestion and Carbs needed notifications are posted so that they stay on the phone. They are copied to the watch as before, Deliver included, when it is false or was never sent, when Garmin Connect says the watch app is not installed, or when the `state` that names the new `run` could not be delivered.

Which works with which:
| | Phone before #316 | Phone with #316 |
| --- | --- | --- |
| Watch before #39 | As today | As today. It ignores the new fields and never sends `alerts`, so the phone's notifications are still copied to it |
| Watch with #39 | Glucose, boluses, pre-boluses and Log carbs work. No forecast, suggestion, Carbs needed or Correction, and carbs on board shows "–". The phone's notifications are still copied | Everything |

Outcomes: `sending`, `sent`, `notSent`, `noAnswer`, `canceling`, `canceled`, `cancelNoAnswer`, `logged`, `notLogged`.

Rules:
1. The phone remembers every `id`. The same `id` again returns the remembered outcome and does nothing else, so one request can never deliver twice.
2. A `bolus`, `cancel` or `carbs` that arrives more than 60 seconds after `sentAt` is not acted on. A late `bolus` answers `notSent` and a late `carbs` answers `notLogged`, so Try again can never log carbs twice.
3. `check` only reads. It never sends a bolus.
4. The phone writes the `id` to storage before it asks the pump, so a restart cannot lose track of a request.
5. `sent` means the pump accepted the bolus. Anything uncertain is `noAnswer`.
6. A bolus from the watch needs no tap on the phone and has no unit limit beyond the pump's own. This is decided.
7. A reading counts as old after 10 minutes and as no reading after 30, on the watch and the phone alike.
8. The watch takes only the answer whose `id` it is waiting for, and a quote only for the carbs on screen. It waits at most 70 seconds for any answer, a quote included. Then it shows No answer (Not logged for carbs; for a quote, the keypad again with the carbs still typed). The limit is longer than the phone normally needs, which is a few seconds for the message and the pump. It also passes rule 2's 60 seconds, so once the watch shows No answer the phone can no longer act on that request. A cancel follows `state.bolus` from the moment it is sent, so a lost answer does not leave it waiting: `canceled` there ends it at once, and `cancelNoAnswer` once the state or an answer has shown this cancel `canceling` (an earlier cancel's may still be showing). A cancel answered `canceling` keeps Canceling, and its own answer is still taken until the cancel ends. If the state stops naming that bolus, or the cancel has had no answer 20 seconds after it was sent (the answer and the states after it may all be lost), the watch sends a `check` for it, then another every 10 seconds until one settles the cancel, so a lost answer to a check is asked again. The whole cancel, its checks included, ends within 70 seconds of the cancel, in `cancelNoAnswer` if nothing settled it. During a cancel, a check that answers `noAnswer` or `cancelNoAnswer`, or cannot be sent, also ends in `cancelNoAnswer`, whose Try again cancels again. A check answered `sending` shows Sending and follows `state.bolus` until the check's 70 seconds end, then No answer with Check again. Following reads the phone's own `state.bolus`, never the bolus the watch saved.
9. The watch keeps a bolus it sent (`id`, `units`, `carbs`, sent time) in its own storage, so a restart does not forget it. A bolus a version 1 watch stored, in tenths, is kept after the upgrade as ten times as many hundredths, which is exact and keeps its Check again. Until the phone's state names that bolus, or 70 seconds after sending, Actions shows Check again for it. A `notSent` answer for it ends this at once, so Try again works straight after Not sent; a `sent` answer does not.
10. The watch offers Bolus only when there is no bolus, or its outcome is `notSent` or `canceled`, or it is `sent` and no longer `running`. A `sent` bolus still `running`, `canceling` and `cancelNoAnswer` offer Cancel bolus. Every other outcome, including one the watch does not know, offers Check again. Deliver and Try again look again just before sending and go back to Actions if Bolus is no longer offered.
11. The watch ignores a message that is malformed or of a `v` or `type` it does not know, a `state` whose `now` is older than the state it shows, and a `quote` or `result` whose `id` it is not waiting for. It takes each answer once. It sends `refresh` when the app starts, and again whenever it has sent the phone nothing for 5 minutes while open. Until the first `state` arrives, it shows Pump not connected, so Bolus is dark.
12. When Garmin Connect reports that a request could not be delivered (the phone is not connected, or Garmin Connect is not running), the watch ends that wait at once in its no-answer screen. A `carbs` request still waits its 70 seconds before Not logged, because a delivery report can be wrong, and Try again before then could log twice.
13. The phone sends `state` as soon as anything it shows changes: insulin on board, the pump's last bolus, the current bolus or its outcome, a new reading, or the pump connecting or not. It also sends it after every answer, and at least once a minute (every 10 seconds while a bolus from the watch is in progress), to a watch it has heard from in the last 15 minutes. A `state` that could not be delivered is followed by the state once more, 5 seconds later. The watch redraws on every `state` it takes.
14. The watch saves the last `state` it receives, and the app opens on it at once (Connor: "always have the latest glucose ready to go"). The readings show with their real age, so an old one shows as old and one past 30 minutes as no reading. Insulin on board shows only while the last reading is not yet old. `pump` and `bolus` are not taken from a saved state, so Bolus stays dark until the phone answers. With nothing saved, the app opens on no reading. While the app is closed, the watch still wakes for each `state` from the phone and saves it, so the phone keeps sending `state` on each new reading whether or not the app is open.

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
