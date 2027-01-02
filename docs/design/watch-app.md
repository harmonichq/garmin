# Harmonic watch app — design lock
Status: locked 2026-12-16. The app is now one screen: [watch-app-one-screen.md](watch-app-one-screen.md) replaces the screens here (#39). The glance and the tokens still hold.
Embodiment: greenfield (build)
Stack: Monkey C, drawn by hand (no component library; screen-grain review, no sync)
Frames: 454x454 round

## Navigation
- Glucose, then Actions: two screens in Garmin's page loop, swiped up and down, with page dots on the left.
- Touch and hold on the watch face's glucose always opens Glucose. A running bolus never changes that.
- A glance in Garmin's glance list opens the app.

## Screens
- Glucose — owns: the reading, its trend arrow and age, the glucose chart with its target lines and bolus dots, insulin on board, and the chart's hours.
- Actions — owns: Bolus, Pre-bolus and Log carbs, as three blocks with the icon over the word: Bolus and Pre-bolus side by side, Log carbs the same size under them. Each block is 200 x 104. Also shows the reading, insulin on board, and the last bolus as amount and time since. The reading's age is on Glucose only.
- Bolus — owns: typing the carbs, then adjusting the units and Deliver. Two screens.
- Pre-bolus — owns: the units to bring the reading down to the pre-bolus target, adjusted and delivered on one screen. The target comes from the phone's Settings and is shown, not changed, on the watch.
- Finish — owns: the bolus that finishes a pre-bolus. Bolus's two screens, with the pre-bolus taken off the units.
- Log carbs — owns: typing and logging carbs.
- Glance — owns: the chart, as large as Garmin's card allows, with the reading, arrow and age under it. No bolus dots.
- Not on the watch: pump status, delivery progress, undoing a carb entry, recommendations, history, high and low alerts.

## States
- Glucose: in range; low (red top, number and arrow); high (yellow top, number and arrow); old reading (grey top, number and arrow, amber age, a dotted trail from the last reading to a ring at now), up to 30 minutes; no reading, over 30 minutes (two amber dashes, a small amber "No reading", the chart and its trail stay).
- Actions: the top follows the reading as on Glucose. Over 30 minutes without a reading, amber "No reading" takes the number's place. The last bolus is hidden with no insulin on board, or when it was more than five hours ago. Bolus running: Bolus becomes Cancel bolus. Pump not connected: the message replaces insulin on board, Bolus is dark and cannot be tapped, Log carbs still works.
- Pre-bolus waiting: from Sent to pump until Finish, the X, or 30 minutes. Bolus reads Finish; the Pre-bolus block turns blue with an X; the last-bolus line names the pre-bolus ("Pre-bolus 3.08 U, 12m ago"). After 30 minutes Actions goes back to Bolus and Pre-bolus, silently.
- Pre-bolus ended: an X, "Pre-bolus ended", the units and Undo. Stays until he taps Undo or swipes back. Undo makes the pre-bolus wait again; it sends no insulin.
- No answer yet: after a bolus with no answer, Check again takes the place of Bolus on Actions until the pump answers.
- Bolus result: sending (no button); sent; not sent (Try again); no answer from pump (Check again); canceled, with the units delivered; cancel with no answer (Bolus may still be running, Try again).
- Waiting screens share the Sending layout, with their own word: Checking after Check again, Canceling after Cancel bolus, Logging after Log.
- Log carbs result: logged; not logged (Try again).
- Glance: in range; low; high; old reading, with the same trail; no reading, with the words in the number's place.

## Interaction map
- Swipe up or down — moves between Glucose and Actions.
- Tap the chart — steps through 1, 3, 6, 12 and 24 hours.
- Deliver — sends the bolus. Sent closes by itself to Actions.
- Pre-bolus — opens the Pre-bolus units screen, with the dose from the phone. Its Deliver works as Bolus's, with the same results.
- Finish — opens the carbs keypad, then the units with the pre-bolus taken off; the line reads "45 g, Pre-bolus −3.08". Swiping back from the units returns to the keypad to change the carbs, as in Bolus.
- The X on a waiting pre-bolus — ends it at once and opens Pre-bolus ended.
- Check again — asks the pump what happened. It never sends the bolus a second time.
- A screen that closes by itself has no buttons. A result with a button stays until he acts or swipes back.

## Pre-bolus details decided in the build
- Pump not connected: Pre-bolus is dark and cannot be tapped, as Bolus is.
- Bolus running: Cancel bolus takes Bolus's place, as before; Pre-bolus is dark while it runs.
- A pre-bolus is a bolus on the chart: the same blue dot.
- The glance does not change.
- Words: Pre-bolus, Target, Finish, Pre-bolus ended, Undo. All from the phone.

## Tokens
- Text #F2EDE2, quiet text #A49C90. In range #9BD98F, high #EFCF4C, low #EE6457, old or disconnected #D7A75C, target lines #7EC476.
- Bolus and bolus dots #7AA8E6; Log carbs and its icon #86BDBD; Cancel bolus #EE6457. From Harmonic's `frontend/ui/tokens.css`, except in range, brightened for the watch.
- Type: the watch's own, regular weight. Yantramanav for numbers, Roboto for words. No text under 31 px.
- Keypads: number keys 66 px tall, Next and Log 78 px, backspace in the keypad.
- Depth: buttons lit from above with a bright top edge and a shadow; the chart is a plain line, with no glow or shading (2026-12-20, below).
- Pictures: `mockups/round-4/final.png`, drawn by `mockups/draw4.py`.

## Bans
- No microcopy: the title, the fields and the button say what a screen does.
- Plain words only, on screen and in conversation. No coined names for situations.
- Colour is never the only signal.
- No green fill or glow behind the chart. No faces.
- No bolus dot over the chart's numbers.

## Amendments
- 2026-12-16 Connor, on the two screens: "the first thing you get bounced to is your current Dexcom readings and [...] insulin on board"; "tap the graph to switch between 1, 3, 6, 12, and 24-hour views"; "the next screen could be a headline glucose number and then a bolus button and a log carbs button. And if a bolus is currently in process, that bolus button becomes a canceled bolus button."
- 2026-12-16 Connor, on additions: "I don't want the behavior of touching and holding the watch face to change where the user ends up"; "I also don't think I need a pump status on the screen"; after Deliver, "it's just, you know, a bolus has been sent to the pump"; "I don't need to undo carb entries"; "we'd need some way to indicate whether or not things are live and connected"; the glance "needs to look nice".
- 2026-12-16, look: "more cutesy, more well designed, more kinda using some of the stock design elements that Garmin uses".
- 2026-12-16, glance: "I need the chart to be as big as possible." The number goes under it, as Garmin's steps glance does, or smaller to its left, as heart rate does.
- 2026-12-16, colour: "this matrix, green and black, I really don't like." Then: "the charts don't need to not be green [...] the hint of green that you were putting on black [...] was not great. It needs to thematically match with harmonic". The line and target lines may be green; no green fill or glow. Colours, type and glyphs come from Harmonic's `frontend/ui/tokens.css` and `icons.tsx`, not its older DESIGN.md palette.
- 2026-12-16, character drop rejected: "I don't want it to look like a fourth grader's art project." No faces.
- 2026-12-16, depth: "why did everything become really flat? I thought the Garmin guidance was a little bit more showy than that". Harmonic's colours, type and glyphs with Garmin's depth: lit gradients, shadows, a glowing trace. Pictures: `mockups/round-4/`.
- 2026-12-16, glance chosen: "The one on the left." A, number under the chart. Picture: `mockups/round-4/q1-glance.png`.
- 2026-12-16, type: "the font weight is way higher than anything they use." The watch's own fonts at regular weight: Yantramanav for numbers, Roboto for words. Not Harmonic's Inter.
- 2026-12-16, Glucose screen chosen: "Number above the chart". Picture: `mockups/round-4/q2-main.png`, left.
- 2026-12-16, Actions screen chosen: "Stacked buttons". Picture: `mockups/round-4/q3-buttons.png`, left.
- 2026-12-16, Bolus entry chosen: "Two screens". Type carbs, then adjust the units and Deliver. Picture: `mockups/round-4/q4-bolus.png`, right.
- 2026-12-16, Log carbs chosen: "Teal, its own colour". Picture: `mockups/round-4/q5-log.png`, right.
- 2026-12-16, how changes happen: "If you think it might be bad, render an A B and say, Do you want me to change this? [...] But don't just go and make decisions without running them by me at all". Parts shown and not commented on stay as they are.
- 2026-12-16, Log carbs top: "the blue top is fine", for consistency with the other screens. Picture: `mockups/round-4/q5b-top.png`, right.
- 2026-12-16, after Deliver: just the message, "Sent to pump", and it closes by itself to Actions, where Cancel bolus is while the bolus runs. He first picked "With Cancel bolus", then: "if it closes by itself, then we shouldn't have a cancel button on that screen. We should not be backing the user out of a control". A screen that closes by itself has no buttons. Picture: `mockups/round-4/q6-sent.png`, right.
- 2026-12-16, after Log: "I like it". The amount and "Logged", closing by itself. Picture: `mockups/round-4/q7-logged.png`.
- 2026-12-16, bolus not sent: "yep". The amount, "Not sent" and Try again; stays open until he acts. Picture: `mockups/round-4/q8-failed.png`.
- 2026-12-16, pump not connected: "I like it". Bolus dark and not tappable, Log carbs still works, the message in place of insulin on board. Picture: `mockups/round-4/q9-offline.png`.
- 2026-12-16, bolus running: "I like it". Picture: `mockups/round-4/q10-running.png`.
- 2026-12-16, after Cancel bolus chosen: "With what you got". Closes by itself. Picture: `mockups/round-4/q11-canceled.png`, right.
- 2026-12-16, low: "I like it". Picture: `mockups/round-4/q12-low.png`.
- 2026-12-16, boluses on the chart: "I think dots or something for boluses in the same way that the insulin pumps view has it would be great".
- 2026-12-16, bolus dots chosen: "Along the bottom". Blue dots under the chart on Glucose. Picture: `mockups/round-4/q14-boluses.png`, left.
- 2026-12-16, old reading: "I like it", then: "the dot continues to march forward even when you don't have a reading to show like how long". The chart's dot sits at the current time; the line stops at the last reading.
- 2026-12-16, old reading, final: "Cool, go for it". Solid dot at the last reading, a dotted trail, a hollow ring at the current time; no clock time. The trail shows only once the reading counts as old. Picture: `mockups/round-4/q16-gap.png`, left.
- 2026-12-16, high chosen: "Yellow top and number". Picture: `mockups/round-4/q17-high.png`, right.
- 2026-12-16, Actions top follows the reading (red low, yellow high, grey old): "I like it". Picture: `mockups/round-4/q18-actions-low.png`.
- 2026-12-16, glance: "No bolus dots". Picture: `mockups/round-4/q19-glance-dots.png`, left.
- 2026-12-16, glance with an old reading: "I like it". Same dotted trail. Picture: `mockups/round-4/q20-glance-old.png`.
- 2026-12-16, no reading: "I like it". Picture: `mockups/round-4/q21-none.png`.
- 2026-12-16, no answer after Deliver: "I like it". Check again asks the pump what happened and never sends the bolus a second time; stays open until he acts. Picture: `mockups/round-4/q22-unknown.png`.
- 2026-12-16, carbs not logged: "I like it". Picture: `mockups/round-4/q23-unlogged.png`.
- 2026-12-16, between Deliver and the result: "I like it". Sending, a spinning ring and no button. Picture: `mockups/round-4/q24-sending.png`.
- 2026-12-16, Actions while a bolus has no answer: "Sure", to the recommended A. Check again takes the place of Bolus until the pump answers. Picture: `mockups/round-4/q25-after.png`, left.
- 2026-12-16, cancel with no answer: "I like it". "Bolus may still be running / No answer from pump", with a red Try again that sends the cancel again; stays open until he acts. Picture: `mockups/round-4/q26-uncanceled.png`.
- 2026-12-16, bottom button on both keypads: "maybe somewhere in between the two". Next and Log are 78 px tall (were 60; 96 was too far); number keys are 66 px (were 71). Picture: `mockups/round-4/q29-next-mid.png`.
- 2026-12-16, backspace: stays in the keypad. Moving it up by the number left a long empty 0 key: "No". Keypad: `mockups/round-4/q30-delete.png`, left. His photo of Garmin's calculator, as a reference for what Garmin finds big enough and not a design to copy: keys roughly 50 px tall, backspace beside the number.
- 2026-12-16, small text: "Garmin's smallest size". No text under 31 px, the watch's smallest system font (6.95 pt at 326 ppi), on every screen. Picture: `mockups/round-4/q31-text.png`, right.
- 2026-12-16, Actions: "dropped the minutes ago on the reading". Number, insulin on board, last bolus; an old reading still turns the number and top grey. Picture: `mockups/round-4/q33-actions-lines.png`, right.
- 2026-12-16, a bolus dot that would cover the "70": "the scale is more important than an old dot. Drop the dot." The chart's numbers always show.
- 2026-12-16, last bolus on Actions: hidden when there is no insulin on board, or when the last bolus was more than five hours ago ("I don't want to show the last bolus if there's no insulin on board or if [...] longer than five hours ago"). Layouts must hold the longest values, for example a 12.6 U bolus.
- 2026-12-16, last bolus wording: "shorter words is fine". "Bolus 12.6 U, 4h 48m ago"; under an hour, "Bolus 3.2 U, 40m ago". Picture: `mockups/round-4/q36-longest.png`, right.
- 2026-12-16, two dashes for no reading on Actions: "I don't know what that is". Replaced with words.
- 2026-12-16, no reading, corrected: "if we haven't had a reading in thirty minutes, we should get the double dashes". Up to 30 minutes, an old reading is the grey number with its age. After 30 minutes, two dashes with a small amber "No reading" at 31 px, on both screens. This replaces the words-only version above.
- 2026-12-16, both screens over 30 minutes without a reading: "Alright, take it. It's fine". The chart and its trail stay. Picture: `mockups/round-4/q37-none.png`.
- 2026-12-16, dashes and "No reading": fine on Glucose, where they stand alone. Rejected on Actions and the glance: "they don't tie together in any way", "the dashes just look like a UI element". Replaced below.
- 2026-12-16, over 30 minutes without a reading, Actions and glance: "Just the words". Amber "No reading" where the number goes, no dashes. Glucose keeps its dashes. Picture: `mockups/round-4/q39-tied.png`, right.
- 2026-12-16, whole watch design, every screen and the glance: "Locked". Picture: `mockups/round-4/final.png`.
- 2026-12-16 Connor, reopening no reading on Glucose after the lock: "if the dashes were the same color as the words no reading, it'd be fine", then "Amber dashes on both" (the watch's Glucose and the phone's Now). Actions and the glance keep just the words. Picture: `mockups/round-4/q43-amber-dashes.png`.
- 2026-12-17 Connor, pressed look: "yes", to A. A button, key or Next/Log bar shows darker and 2 px lower; its word and icon darken and move with it. Every button, key and bar has it; the dark Bolus while the pump is not connected does not. Picture: `docs/design/pressed/log-carbs-held-a-b.png`, middle. The watch says nothing when a finger lands, only when it lifts, so after trying it: "Why can't we use the tap logic for 'pressed' icons on the calculator buttons". A tap shows the control held at once for about 120 ms, then acts and shows it normal; a second tap meanwhile acts the first at once.
- 2026-12-17 Connor, page indicator: "I was fine with the little circles on the left as the page indicator [...] The only part I didn't like was the fact that they did not stay static when you scrolled." Garmin's page loop can't draw them or hide its own indicator, so the app slides the pages itself, under the dots. After trying it on the watch: "The dots themselves are fine though". The locked dots stay on the left and stay still while the pages slide.
- 2026-12-17 Connor, on insulin amounts: "insulin amounts are two decimal places, not 1". Every insulin amount the watch shows is in hundredths: the units screen's dose, the results' amounts, the last bolus, the bolus in progress, insulin on board and what a canceled bolus delivered ("Bolus 12.65 U, 4h 48m ago", "6.70 U bolus sent"). − and + step 0.01 U, and − stops at 0.05 U, the pump's smallest bolus; Deliver does nothing under it. From 10 U, two decimals are wider than the room between − and +, so only then the units are drawn smaller to fit (90 px instead of 112 for "12.65"). That size change has not been shown to Connor yet. Picture: `docs/design/hundredths/units-two-decimals.png`.
- 2026-12-17 Connor, on speed: "this app needs to be fast as fuck. We can sacrifice some look if that's needed". When the app opens, Glucose shows the reading, its age and insulin on board first, and the chart a moment later. Every other speed change keeps the look as it is.
- 2026-12-17 Connor, pre-bolus to target (#31). Where it starts: "icon OVER word", the three matching blocks. The beside-word versions squeezed the words: "they all suck". Picture: `mockups/prebolus/q1b-same.png`, left.
- 2026-12-17, what Pre-bolus opens: "we skip the target setting on the watch". Straight to the units, with "Target 80" from the phone. Picture: `mockups/prebolus/q2-opens.png`, left.
- 2026-12-17, while a pre-bolus waits: "A, tap to end it". Picture: `mockups/prebolus/q3-pending.png`, left.
- 2026-12-17, after the X: "B, with Undo". It stays until he acts, since a screen that closes by itself has no buttons. Picture: `mockups/prebolus/q4-ended.png`, right.
- 2026-12-17, Finish: "it should show what was taken off". Picture: `mockups/prebolus/q5-finish.png`, right.
- 2026-12-17, whole pre-bolus flow: "I'm locked. Good". Picture: `mockups/prebolus/flow.png`.
- 2026-12-17, carbs at Finish: he needs to change them there. Finish starts on the carbs keypad and the units swipe back to it: "Oh sick".
- 2026-12-17, in the build: "Cancel bolus" (178 px at 31 px) only just fit the locked 182 px block. "B, wider blocks": all three are 200 px wide. Picture: `mockups/prebolus/b1-cancel.png`, right.
- 2026-12-20, chart, in the build: "get this app and glance as fast as possible at the cost of visual fidelity. Please drop the re-drawn glow, it causes the app and glance to stutter on load and reduces the ability to instantly interact." Glucose's and the glance's chart is the plain line: no glow, no shading, no round joins. The data field's chart is unchanged.
- 2027-01-02 Connor, glance, on the watch: "the glance still takes a second to load in and it like flashes the line whenever I swipe to the glance on my watch... have it be like a steady state picture". The glance appears whole at its first draw: reading, arrow, age and chart together. It redraws only for a new state or a new age. Then, on making it faster: "if we need to simplify the glance to make it come out faster, that's fine". Its line runs straight from reading to reading, and its targets are thin solid lines, not dots. Picture: `docs/evidence/glance/simpler-chart.png`, After.
