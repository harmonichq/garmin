# W1 evidence: every screen state, design beside simulator

The left picture is the locked design (`mockups/draw4.py`), drawn alone by `tools/design_refs.py`.
The right picture is the app in the Connect IQ simulator (Venu 4 45mm), captured by `tools/evidence.py`.
All readings are made up.

## Glucose

| State | Design | Simulator |
|---|---|---|
| glucose-in-range | ![design](design/glucose-in-range.png) | ![simulator](glucose-in-range.png) |
| glucose-24-hours | ![design](design/glucose-24-hours.png) | ![simulator](glucose-24-hours.png) |
| glucose-low | ![design](design/glucose-low.png) | ![simulator](glucose-low.png) |
| glucose-high | ![design](design/glucose-high.png) | ![simulator](glucose-high.png) |
| glucose-old-reading | ![design](design/glucose-old-reading.png) | ![simulator](glucose-old-reading.png) |
| glucose-no-reading | ![design](design/glucose-no-reading.png) | ![simulator](glucose-no-reading.png) |

## Actions

| State | Design | Simulator |
|---|---|---|
| actions | ![design](design/actions.png) | ![simulator](actions.png) |
| actions-low | ![design](design/actions-low.png) | ![simulator](actions-low.png) |
| actions-high | ![design](design/actions-high.png) | ![simulator](actions-high.png) |
| actions-old-reading | ![design](design/actions-old-reading.png) | ![simulator](actions-old-reading.png) |
| actions-no-reading | ![design](design/actions-no-reading.png) | ![simulator](actions-no-reading.png) |
| actions-bolus-running | ![design](design/actions-bolus-running.png) | ![simulator](actions-bolus-running.png) |
| actions-no-answer-yet | ![design](design/actions-no-answer-yet.png) | ![simulator](actions-no-answer-yet.png) |
| actions-pump-not-connected | ![design](design/actions-pump-not-connected.png) | ![simulator](actions-pump-not-connected.png) |
| actions-pump-not-connected-no-answer | (no picture: built from the pump-not-connected and no-answer pieces) | ![simulator](actions-pump-not-connected-no-answer.png) |
| actions-pump-not-connected-bolus-running | (no picture: built from the pump-not-connected and bolus-running pieces) | ![simulator](actions-pump-not-connected-bolus-running.png) |

## Bolus

| State | Design | Simulator |
|---|---|---|
| bolus-carbs | ![design](design/bolus-carbs.png) | ![simulator](bolus-carbs.png) |
| bolus-units | ![design](design/bolus-units.png) | ![simulator](bolus-units.png) |
| bolus-units-no-carbs | (no picture: the units screen with a 0 g quote) | ![simulator](bolus-units-no-carbs.png) |
| bolus-quote-waiting | (no picture: the waiting ring after Next, with the carbs and no word) | ![simulator](bolus-quote-waiting.png) |
| bolus-sending | ![design](design/bolus-sending.png) | ![simulator](bolus-sending.png) |
| bolus-sent | ![design](design/bolus-sent.png) | ![simulator](bolus-sent.png) |
| bolus-not-sent | ![design](design/bolus-not-sent.png) | ![simulator](bolus-not-sent.png) |
| bolus-no-answer | ![design](design/bolus-no-answer.png) | ![simulator](bolus-no-answer.png) |
| bolus-checking | ![design](design/bolus-checking.png) | ![simulator](bolus-checking.png) |
| bolus-canceling | ![design](design/bolus-canceling.png) | ![simulator](bolus-canceling.png) |
| bolus-canceled | ![design](design/bolus-canceled.png) | ![simulator](bolus-canceled.png) |
| bolus-cancel-no-answer | ![design](design/bolus-cancel-no-answer.png) | ![simulator](bolus-cancel-no-answer.png) |

## Log carbs

| State | Design | Simulator |
|---|---|---|
| log-carbs | ![design](design/log-carbs.png) | ![simulator](log-carbs.png) |
| log-carbs-logging | ![design](design/log-carbs-logging.png) | ![simulator](log-carbs-logging.png) |
| log-carbs-logged | ![design](design/log-carbs-logged.png) | ![simulator](log-carbs-logged.png) |
| log-carbs-not-logged | ![design](design/log-carbs-not-logged.png) | ![simulator](log-carbs-not-logged.png) |

## Where the simulator differs from the design

* The line's glow shows only above the line (glucose-in-range). The device draws a translucent line stroke as a dark opaque band, so the glow is drawn solid and sits behind the shading.
* The top light shows visible bands, most of all in red (glucose-low, actions-low). The watch draws in 16-bit colour, which cannot hold a smooth fade.
* The 24-hour chart's last three hours and its bolus dots differ (glucose-24-hours). The made-up readings and bolus times are not the design's; the drawing rules are the same.
* The waiting ring sits at a different angle (bolus-sending, bolus-checking, bolus-canceling, log-carbs-logging). It spins, so each capture catches it somewhere else.
* The dots after an old reading sit at different times (glucose-old-reading). The made-up reading is a different age from the design's.
