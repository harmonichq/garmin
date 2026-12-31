# Harmonic on phone and watch: system spec

2026-12-16. The design pages decide what screens look like: `docs/design/watch-app.md` here, and `docs/design/harmonic-app.md` in `harmonichq/harmonic-diabetes`. This page decides how the parts fit, the order of work, and what Connor tests himself.

## What it replaces
One Android app named Harmonic, built from the ControlX2 fork, replaces the Harmonic website, Tandem's t:slim app and ControlX2. One Garmin watch app, with its glance and a data field, replaces CGM+ GB. Upstream ControlX2 fixes must still merge, so new work goes in new files and modules where it can.

## Repos
- `harmonichq/harmonic-diabetes`: the phone app, a fork of ControlX2. `docs/HARMONIC.md` there says how fixes move both ways.
- `harmonichq/garmin`: the watch app, glance and data field. This repo.
- `harmonichq/harmonic`: the engine and today's website.

## Parts
- Phone app: holds the pump connection, reads glucose, works out doses, stores the data, runs Harmonic's engine, and answers the watch.
- Watch app: shows what the phone last sent, and asks the phone to act. It never works out a dose and never talks to the pump.
- Watch face: shows glucose from the watch app's published value; touch and hold opens the app.
- Harmonic's engine: stays Python, in Harmonic's own repo, and runs on the phone when the app is opened. Screens show the last results with their age while new ones are worked out.

## Where data comes from
- Glucose: from the pump first, over the Bluetooth link the phone app already holds. The phone asks the pump for each reading just after it is due, and keeps the G6 and G7 readings in the pump's history. When the pump's reading is 2 minutes late, or the pump is not connected, the phone asks Dexcom Share over the internet, if signed in. A reading that arrives from both is kept once, the pump's copy winning. This replaced Share-only glucose (Connor, 2026-12-16: "Share only") on 2026-12-20: harmonichq/harmonic-diabetes `docs/adr/adr-124-glucose-sources.md`. With no internet, readings keep coming from the pump; Share's stop until it returns.
- Planned, not in the app yet: the phone's own Bluetooth link to the G7, used when the pump's reading is late and a sensor is paired, before Share (harmonichq/harmonic-diabetes#124, pieces 4a, 4b and 6; its screens are locked in harmonichq/harmonic-diabetes `docs/design/harmonic-app.md`, "Glucose sources"). The G7 keys it needs are added at build time and never committed. Share stays for now; removing it is a later ticket.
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

Watch to phone, each with a new random `id` and `sentAt` (only carbs whose answer was lost go again under their own `id`, rule 2):
- `refresh`
- `quote`: `carbs`, and `kind` (`preBolus`, with `carbs` 0) to ask for a pre-bolus.
- `bolus`: `units`, `carbs`. A pre-bolus adds `kind` (`preBolus`), `target` and `belowTarget` from its quote. A Finish adds `kind` (`finish`), `preBolusId` and `preBolus` from its quote.
- `endPreBolus`: `preBolusId` (the X)
- `undoEndPreBolus`: `preBolusId` (Undo after the X)
- `cancel`: `bolusId`
- `check`: `bolusId`
- `carbs`: `grams`, and `candy` and `count` when he counted candy (see Candy)
- `sound`, `soundEnd`, `soundDrop`, `askMic`, `mealSave`, and `meal` in `bolus` and `carbs`: see Speak a meal

Pre-bolus (#31, the phone's pre-bolus from harmonichq/harmonic-diabetes#54):
- The phone works out every pre-bolus number with the same math as its Bolus panel: the dose, Below target and the Finish's Pre-bolus line. The watch only shows them.
- While `state.preBolus` names a pre-bolus, every carbs quote is a Finish, and a `bolus` named `finish` that the pump takes ends it. A `finish` whose `preBolusId` no longer names the waiting pre-bolus is sent as a plain bolus of its units.
- A pre-bolus quote with no usable reading (none, or over 30 minutes old) gets no answer, as a carbs quote with no quote; the watch goes back to the keypad when its wait ends.
- `endPreBolus` and `undoEndPreBolus` have no answer; the next `state` shows them. The watch hides a pre-bolus it has ended until the state stops naming it or Undo sends it back, and hides any pre-bolus 30 minutes after its `sentAt`, so an old saved state cannot show one.
- A watch that predates these fields ignores them, so they stay in version 2.

One screen (#39, harmonichq/harmonic-diabetes#316). These fields and messages are for the one-screen watch app (`docs/design/watch-app-one-screen.md`). They stay in version 2, as each side ignores what it does not know. Doses here are hundredths of a unit, as in `quote`. Glucose is mg/dL, carbs are whole grams, and times are Unix seconds. A field is left out when the phone has nothing for it. A new field that is malformed is dropped alone; the rest of its message is still taken.

New in `state`:
- `features`: 1, and 2 with extended boluses (below). The phone takes the new requests below. Without it (an older phone) the watch never sends them, except `posts`, which an older phone ignores.
- `forecast`: `at` (the time of the reading it was worked out from), `line` (up to 24 glucose values, 5 minutes apart, the first 5 minutes after `at`), `lowest`, and `lowestAt` (a time). The first 6 values, to 30 minutes, are the pump's forecast as the phone's chart draws it, with its dots at the 3rd and 6th; the rest is Harmonic's. Left out whenever the phone pauses it. The phone's Forecast on chart switch is for its own chart and does not affect it.
- `carbsOnBoard`: `grams` and `at`, the time of its reading. The watch shows "–" once `at` is over 10 minutes old, or with none.
- `suggestion`: `id`, `run`, `units`, `needed`, `lowest`, `target`, `at` (its reading's time), and `quiet` (true while suggested boluses are muted on the phone, between the Start and End he sets under Settings → Suggestions → Mute; before harmonichq/harmonic-diabetes#377 it was true while Control-IQ's Sleep was on: it shows, and does not notify).
- `carbsNeeded`: `id`, `run`, `grams`, `lowIn` (minutes from `at`; 0 is low now), `lowest`, `at`.
- `open`: `suggestion` or `carbsNeeded`. In one state only, after he pressed Open on that notification (see Notifications). The watch app opens on it. A saved state's `open` is ignored.
- `id` is new at every reading. `run` stays while the suggestion goes on. A dismissed one is left out.
- The watch hides a `forecast`, `suggestion` or `carbsNeeded` 10 minutes after its `at`, by its own clock, so a saved state cannot show an old one. A `lowest` or a value under 40 shows as "<40".

New in `quote`, for a carbs quote, a Finish included, and for a pre-bolus quote without `off`. `units` keeps its meaning: the dose with Correction on, or for the carbs alone with no reading.
- `forCarbs`: the dose for the carbs. `correction`: blood sugar and on board together; it can be under 0. `reading` (mg/dL) and `readingAt`: the reading it used. With no usable reading `correction`, `reading` and `readingAt` are left out, and Correction is off and takes no tap.
- `off`: the dose with Correction off, so the switch needs no second message: `units`; `preBolus` for a Finish; and `notTakenOff`, only with the reading under 70, for the red line. Left out with no reading, and for a pre-bolus, which is all correction.
- The parts can add up to under 0 while `units` stops at 0. The watch shows them as sent and adds nothing up. With no `forCarbs` (an older phone) it shows the carbs and the dose alone, with no Correction.

New from the watch:
- `bolus` has no new field. A typed dose, or one with Correction off, is just its `units`. A Finish with Correction off sends `off.preBolus` as its `preBolus`. The phone answers any dose over 2500 `notSent`.
- `deliver`: `suggestionId`, `units`: a suggested bolus, as suggested or adjusted. Answered by a `result`, and its request `id` is the bolus's for `check`, `cancel` and `state.bolus`. It is a type of its own, not a `kind` of `bolus`, so a phone that does not know it sends nothing.
- `logNeeded`: `carbsNeededId`, `grams`: Log carbs on Carbs needed, as asked or adjusted. Answered `logged` or `notLogged`.
- `dismiss`: `suggestionId` or `carbsNeededId`, and `run`. No answer; the next `state` shows it gone. The phone dismisses what is live if the `id` or the `run` is its own, so a reading that arrives as he taps does not undo it. The watch hides that `run` at once.
- `refresh` adds `posts`: false, as the watch app posts no notification of its own. The data field leaves it out, and a `refresh` without it changes nothing. A watch app with #39 and without #42 says true when it has the Notifications permission.
- `posted`: `run`. Only from a watch app with #39 and without #42, once it has told him of that run. No answer.

Rules for these:
- **The phone decides.** `deliver` is sent only while its `suggestionId` is the live one: not replaced, not dismissed, not old, no bolus running, no pre-bolus waiting, and every check a `bolus` has. Adjusted `units` pass the same checks. `logNeeded` is logged only while its `carbsNeededId` is the live one. Otherwise nothing is sent or logged, and the answer is `notSent` or `notLogged` with `gone` (true). Rules 1 to 5 below hold for both, the 60 seconds included.
- After `gone` the watch shows Not sent or Not logged without Try again, and it stays until he leaves it. Home then shows what is asked now. Without `gone`, Try again sends the same suggestion under a new request `id`, and the same Carbs needed as rule 2 says.
- While an amount is on screen the watch takes a new `id` only for the same `run` and the same `units` or `grams`, so what he sees is always what the phone has live. When the amount has changed, the screen keeps what it showed and the phone refuses it.
- A `suggestion` or `carbsNeeded` from a saved state can be opened, but Deliver and Log carbs are dark until the phone answers, as Bolus is (rule 14).
- The phone sends `state` when any of these fields changes, by rule 13. When a `run` starts or ends, or `quiet` changes, it goes out whether or not the watch app is open.

Notifications, one buzz for each `run` (#42):
- The phone's own notification tells him. Garmin Connect copies it to the watch, where it stays in the Notification Center. The watch app posts none and does not vibrate, open or closed. Its own closed after 30 seconds, and nothing in Garmin's API keeps one.
- On the watch it has Deliver (a suggested bolus only), Open and Dismiss. Deliver sends the amount the notification shows, by the rules above, once. Dismiss is the phone's Dismiss.
- Open has the phone ask the watch to open the app (`ConnectIQ.openApplication`), and Garmin shows a prompt first. When the app then sends its `refresh`, within 60 seconds of Open, the answering `state` has `open`. With the app open already the phone sends that state at once.
- The app opens on what stands then, with today's amount, and sends nothing. With nothing standing it goes home. A screen he already has open stays, and home does not open it later.
- A phone with #316 keeps the last `posts` it heard, over restarts. While it is true, the phone's notification stays on the phone, unless no `posted` for that `run` has come about 30 seconds after it started. So after this watch app is installed over one with #39, it must be opened once: until then each notification reaches the watch 30 seconds late.

Candy (harmonichq/harmonic-diabetes#427). These fields stay in version 2 too:
- `state.candies`: his candies, the default first, each a list of `id`, name and the thousandths of a gram of carbs in one. Left out when he has none or SparkyFitness is not set up on the phone. The watch leaves out one that is malformed or has no carbs.
- `carbs` adds `candy` (its id) and `count` when he counted a candy. `grams` is the count times the carbs of one, to the nearest gram, and is what Harmonic logs. Plain grams add nothing.
- The phone writes the food diary in SparkyFitness, for both. The watch hears `logged` once the carbs are in Harmonic, and nothing of SparkyFitness.
- Without `candies` Log carbs and its message are as before. A phone that does not know `candy` and `count` logs the grams.

Speak a meal (harmonichq/harmonic-diabetes#430). He taps the microphone on the home screen and says what he will eat. The phone turns it into words and a meal, and saves that in SparkyFitness when he taps Bolus or Log carbs. These stay in version 2 too. `meal` is an id the watch makes for each recording.

Phone to watch:
- `state.speak`: `ready`, `open` (Android will not let Harmonic listen until it is opened on the phone) or `mic` (Harmonic may not use the phone's microphone). Left out when it is not set up. The watch then has no microphone, as for a word it does not know. With `open` or `mic` a tap on it shows that and records nothing.
- `words`: `meal`, `words`: what the phone heard, empty when it heard nothing.
- `meal`: `meal`, `foods` (each with `name`, `under`, `unsure` when it is, and `carbs`, left out when it has no figures), `leftOut` (names) and `total`, left out when any food has no `carbs`. No `foods` means no food was found. Carbs are whole grams.
- `mealSaved`: `id` (the request's), `meal`, `outcome` (`saved`, `notSaved`, or `changed`, when he has changed the meal on the phone), and `why`, the phone's words for why, with `notSaved`.

Watch to phone:
- `sound`: `meal`, `n` (from 0) and `sound`, up to 16384 bytes of Ogg Opus, 16 kHz, one channel. `soundEnd`: `meal`, `pieces`. `soundDrop`: `meal`, when he swipes back before Done or the watch's microphone fails.
- `askMic`: no fields of its own. Sent once when he taps the microphone while `speak` is `mic`, as that screen opens, so the phone can ask him for its microphone again. No answer. Try again there does not send it.
- `mealSave`: `meal`. Rule 2's 60 seconds hold for it.
- `bolus` and `carbs` add `meal` when the carbs are a saved meal's.

Rules for these:
- The sound goes while he talks, one message at a time, with all that waits joined up to 16384 bytes. One that was not delivered goes again with the same `n`, up to 5 times. With no word from the link on one for 30 seconds the watch gives up. A recording ends at Done or at 60 seconds.
- The watch waits 90 seconds after `soundEnd` for `words`, then 150 for `meal`. It takes only those for its last recording. Try again records again, under a new `meal`.
- A food with no `carbs` is not 0 g: there is no total, and Bolus and Log carbs are dark.
- **Nothing uses the carbs before `saved`.** Only then does the watch send the `quote`, or the `carbs`. With `notSaved`, `changed` or no answer in 70 seconds it sends neither.
- Each tap on Bolus or Log carbs, and on Try again after Meal not saved, sends `mealSave`. The phone saves one `meal` once, however often it is asked.
- Try again after Not logged sends `carbs` again with the same `meal`, and the `id` rule 2 says. The phone answers `logged` for a `meal` whose carbs it has already logged, and logs nothing more.
- Only Deliver on the dose screen sends the `bolus`.
- The sound and the words are in no log.

Which works with which:
| | Phone before #316 | Phone with #316 | Phone with garmin#42 |
| --- | --- | --- | --- |
| Watch before #39 | As today | As today. It never sends `posts`, so the phone's notifications are copied to it | The same, with Open |
| Watch with #39 | Glucose, boluses, pre-boluses and Log carbs work. No forecast, suggestion, Carbs needed or Correction, and carbs on board shows "–". The phone's notifications are copied | Everything. The watch app posts its own, and the phone's stay on the phone | The same |
| Watch with #42 | As above | Everything. The phone's notifications are copied, with Deliver and Dismiss and no Open | Everything |

Candy needs the phone and the watch each with harmonic-diabetes#427. With either one older, Log carbs on the watch takes grams, as before.

Speak a meal needs the phone and the watch each with harmonic-diabetes#430. With an older phone there is no `speak`, so the watch shows no microphone and sends none of its messages. An older watch ignores `speak`.

Extended boluses (harmonichq/harmonic-diabetes#324, `docs/design/extended-bolus.md`). These fields stay in version 2 too:
- `state.features` is 2 from a phone that takes the two requests below. The watch offers Extended only then: an older phone would ignore the later part and give all of the bolus at once.
- `state.extended`: the extended bolus whose later part runs, whoever sent it: `bolus` (the pump's number for it), `units` (hundredths, all of it), `atOnce` and `toCome` (thousandths) and `until` (a time). The pump writes what is to come about every 5 minutes. The first comes some seconds after the part now is in, and until then, for up to 15 minutes from Deliver, the phone sends `state` every 10 seconds. The watch hides it 15 minutes after `until`, and does not take it, or `features`, from a saved state.
- `bolus` adds `later` (hundredths) and `minutes`: `units` is still the whole dose, and `later` is the part of it given over that time, as the watch showed it. Only a plain bolus has them. With one of the two missing or malformed, or with a `kind`, the phone ignores the whole message and sends nothing. A split the pump does not take is answered `notSent`.
- `stopExtended`: `bolus` and `atOnce`, as `state.extended` had them. It stops what is still to come. Answered `canceled`, with `delivered` (all it gave, thousandths) when the pump says, or `cancelNoAnswer`. The watch waits 70 seconds for that answer alone: rule 8's following of a cancel is not for it, as `state.bolus` names no later part unless Harmonic sent the bolus, and then only while a stop is under way or had no answer. Try again sends a new `stopExtended` with the same two numbers. Rules 1 and 2 hold for it.
- Once `sent`, an extended bolus is in `state.bolus` only while its part now goes in, and again while a stop of it is under way or had no answer. One with nothing now is not named at `sent`, so a `sent` answer ends the watch's own memory of it (rule 9).

Outcomes: `sending`, `sent`, `notSent`, `noAnswer`, `canceling`, `canceled`, `cancelNoAnswer`, `logged`, `notLogged`.

Rules:
1. The phone remembers every `id`. The same `id` again returns the remembered outcome and does nothing else, so one request can never deliver twice.
2. A `bolus`, `cancel` or `carbs` that arrives more than 60 seconds after `sentAt` is not acted on. A late `bolus` answers `notSent` and a late `carbs` answers `notLogged`, so Try again can never log carbs twice. When no answer came to a `carbs` or `logNeeded` in time, Try again sends it with the same `id` and a new `sentAt`: if the phone had logged it, it answers `logged` again and logs nothing. Once the phone has answered `notLogged`, Try again has a new `id`, because the old one would get that answer every time.
3. `check` only reads. It never sends a bolus.
4. The phone writes the `id` to storage before it asks the pump, so a restart cannot lose track of a request.
5. `sent` means the pump accepted the bolus. Anything uncertain is `noAnswer`.
6. A bolus from the watch needs no tap on the phone and has no unit limit beyond the pump's own. This is decided.
7. A reading counts as old after 10 minutes and as no reading after 30, on the watch and the phone alike.
8. The watch takes only the answer whose `id` it is waiting for, and a quote only for the carbs on screen. It waits at most 70 seconds for any answer, a quote included. Then it shows No answer (Not logged for carbs; for a quote, the keypad again with the carbs still typed, or the meal he said). The limit is longer than the phone normally needs, which is a few seconds for the message and the pump. It also passes rule 2's 60 seconds, so once the watch shows No answer the phone can no longer act on that request. A cancel follows `state.bolus` from the moment it is sent, so a lost answer does not leave it waiting: `canceled` there ends it at once, and `cancelNoAnswer` once the state or an answer has shown this cancel `canceling` (an earlier cancel's may still be showing). A cancel answered `canceling` keeps Canceling, and its own answer is still taken until the cancel ends. If the state stops naming that bolus, or the cancel has had no answer 20 seconds after it was sent (the answer and the states after it may all be lost), the watch sends a `check` for it, then another every 10 seconds until one settles the cancel, so a lost answer to a check is asked again. The whole cancel, its checks included, ends within 70 seconds of the cancel, in `cancelNoAnswer` if nothing settled it. During a cancel, a check that answers `noAnswer` or `cancelNoAnswer`, or cannot be sent, also ends in `cancelNoAnswer`, whose Try again cancels again. A check answered `sending` shows Sending and follows `state.bolus` until the check's 70 seconds end, then No answer with Check again. Following reads the phone's own `state.bolus`, never the bolus the watch saved.
9. The watch keeps a bolus it sent (`id`, `units`, `carbs`, sent time) in its own storage, so a restart does not forget it. A bolus a version 1 watch stored, in tenths, is kept after the upgrade as ten times as many hundredths, which is exact and keeps its Check again. Until the phone's state names that bolus, or 70 seconds after sending, the home screen shows Check for it. A `notSent` answer for it ends this at once, so Try again works straight after Not sent; a `sent` answer does not, but for an extended bolus with nothing now. A Check from the home screen that finds Not sent has no Try again: the watch has not kept whether it was a suggested bolus, a pre-bolus or a Finish, and a plain `bolus` in its place would skip the phone's checks.
10. The watch offers Bolus only when there is no bolus, or its outcome is `notSent` or `canceled`, or it is `sent` and no longer `running`. A `sent` bolus still `running`, `canceling` and `cancelNoAnswer` offer Cancel. Every other outcome, including one the watch does not know, offers Check. Deliver and Try again look again just before sending and go back to the home screen if Bolus is no longer offered.
11. The watch ignores a message that is malformed or of a `v` or `type` it does not know, a `state` whose `now` is older than the state it shows, and a `quote` or `result` whose `id` it is not waiting for. It takes each answer once. It sends `refresh` when the app starts, and again whenever it has sent the phone nothing for 5 minutes while open. Until the first `state` arrives, it shows Pump not connected, so Bolus is dark.
12. When Garmin Connect reports that a request could not be delivered (the phone is not connected, or Garmin Connect is not running), the watch ends that wait at once in its no-answer screen. A `carbs` request still waits its 70 seconds before Not logged, because a delivery report can be wrong, and he would be told Not logged of carbs the phone has.
13. The phone sends `state` as soon as anything it shows changes: insulin on board, the pump's last bolus, the current bolus or its outcome, a new reading, or the pump connecting or not. It also sends it after every answer, and at least once a minute (every 10 seconds while a bolus from the watch is in progress), to a watch it has heard from in the last 15 minutes. A `state` that could not be delivered is followed by the state once more, 5 seconds later. The watch redraws on every `state` it takes.
14. The watch saves the last `state` it receives, and the app opens on it at once (Connor: "always have the latest glucose ready to go"). The readings show with their real age, so an old one shows as old and one past 30 minutes as no reading. Insulin on board shows only while the last reading is not yet old. `pump`, `bolus` and `extended` are not taken from a saved state, so Bolus stays dark until the phone answers. With nothing saved, the app opens on no reading. While the app is closed, the watch still wakes for each `state` from the phone and saves it, so the phone keeps sending `state` on each new reading whether or not the app is open.

## Work, in order
Watch tickets (W) live in this repo and phone tickets (A) in `harmonichq/harmonic-diabetes`. Each row becomes one ticket and one pull request.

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
- Pump alerts as phone notifications ([ticket](https://github.com/harmonichq/harmonic-diabetes/issues/20)). They show on the Pump page and its badge.
