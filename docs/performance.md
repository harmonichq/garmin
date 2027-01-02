# Speed on the Venu 4

Rules for keeping Harmonic's watch app fast on the Venu 4 45mm (`venu445mm`), SDK 9.3.1.
Each claim is tagged:

- **fact**: it is stated in the source linked beside it.
- **theory**: it is reasoned from facts and not measured on the watch. Measure it before relying on it.

The SDK ships the same pages offline under `doc/` in the SDK folder.

## The watch's limits

| Limit | Value | Tag | Source |
|---|---|---|---|
| App memory (heap) for a watch app | 786,432 bytes | fact | `Devices/venu445mm/compiler.json`, `appTypes` |
| Graphics pool, simulator profile | 4,194,304 bytes | fact | `Devices/venu445mm/simulator.json`, `graphicsResourcePoolSize` |
| Graphics pool on the real watch | same as the simulator | theory | not published |
| Display | 454 x 454, 16 bits a pixel, AMOLED | fact | `compiler.json`, `bitsPerPixel`, `displayType` |
| One full-screen picture | 454 x 454 x 2 = 412,232 bytes | fact (arithmetic) | |
| Watchdog | 240,000 | fact | `simulator.json`, `watchdogCount` |
| Timers | 3 by default, 50 ms minimum period | fact | [Timer.Timer](https://developer.garmin.com/connect-iq/api-docs/Toybox/Timer/Timer.html) |

- **theory:** The watchdog counts bytecodes executed before control returns to the system, not time. A non-staff forum post says so ([thread](https://forums.garmin.com/developer/connect-iq/f/discussion/327072/watchdog-time-limit-knowable)). Split long work across timer ticks.
- **theory:** The pool is shared with the system and other apps, so the space actually free is less than 4 MiB. A non-staff forum post says so ([thread](https://forums.garmin.com/developer/connect-iq/f/discussion/408291/design-pattern-for-drawing-views-in-advance-to-improve-responsiveness/1920399)).

## Pictures and the graphics pool

1. **fact:** Bitmaps, fonts and buffered bitmaps load into a graphics pool separate from the app's heap. The pool caches, purges and reloads them as memory demands. A reference's `get()` locks the resource for as long as the returned object is held. Sources: [Core Topics: Graphics, Graphics Pool](https://developer.garmin.com/connect-iq/core-topics/graphics/), [A Whole New World of Graphics with Connect IQ 4](https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/a-whole-new-world-of-graphics-with-connect-iq-4).
2. **fact:** A purged `BufferedBitmap` is not restored. It comes back blank and must be drawn again. `BufferedBitmap.isCached()` reports whether it survived. Sources: [Core Topics: Graphics](https://developer.garmin.com/connect-iq/core-topics/graphics/), [BufferedBitmap](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/BufferedBitmap.html).
3. **fact:** Locking a buffer keeps it from being purged, but it can run the pool out of space. A full pool throws `OutOfGraphicsMemoryException`. Sources: [Core Topics: Graphics](https://developer.garmin.com/connect-iq/core-topics/graphics/), [OutOfGraphicsMemoryException](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/OutOfGraphicsMemoryException.html).
   - Rule: lock only what the current screen and the next likely screen need. Release the rest, so the pool purges it instead of failing.
   - Rule: wrap every `createBufferedBitmap(...).get()` in `try`, and have a way to draw without the buffer.
4. **fact:** `packingFormat="default"` is the fastest to load and supports alpha, but it is uncompressed. `png` is the slowest to load, and that cost comes back each time the pool purges and reloads it. `jpg` and `yuv` are lossy. Source: [Core Topics: Resources, Bitmap Packing Formats](https://developer.garmin.com/connect-iq/core-topics/resources/).
   - Rule: pack the baked pictures as `default`. The program file grows, and the watch allows 64 MB (`maxPrgFilespace` in `compiler.json`).
5. **fact:** On 16-bit devices `automaticPalette` defaults to true, which cuts each picture to 256 colours. `dithering` defaults to Floyd-Steinberg. Source: [Core Topics: Resources, bitmap attributes](https://developer.garmin.com/connect-iq/core-topics/resources/).
   - **theory:** Smooth gradients such as the glow can band or speckle under that palette. A 256-colour picture takes less pool memory and blits faster. Check the look before turning `automaticPalette` off.
6. **fact:** Loading a resource is expensive, so do not load resources while handling a screen update. Source: [Core Topics: Resources](https://developer.garmin.com/connect-iq/core-topics/resources/).
   - Rule: load the pictures and fonts a screen will need before it is first drawn. A timer tick right after the previous screen settles works, and so does `onShow`. Include the held look's pictures.
7. **fact:** In 9.3.1, `Graphics.getCachedBitmap` does not exist. Source: [Toybox.Graphics](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics.html) (no such method in the API list).
   - **fact:** From CIQ 4.0.0, `WatchUi.loadResource` returns a `BitmapReference`, not the bitmap. Source: [WatchUi.loadResource](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi.html#loadResource-instance_function).
   - **fact:** A reference allocates nothing until `get()` is called. A held reference does not lock its picture, and `get()` throws `OutOfGraphicsMemoryException` when the pool has no room. Source: [ResourceReference](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/ResourceReference.html).
   - Rule: to load a picture ahead, call `get()` inside `try` and keep the object it returns. Keeping only the reference loads nothing.
8. **theory:** A loaded bitmap stays decoded in the pool until it is purged, so drawing it again costs a blit, not a decode. Garmin's docs talk of loading and reloading, never of decoding per draw.
9. **fact:** `drawBitmap2` can draw part of a picture (`:bitmapX`, `:bitmapY`, `:bitmapWidth`, `:bitmapHeight`) or tint it (`:tintColor`), and the Venu 4 supports it. Source: [Dc.drawBitmap2](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/Dc.html#drawBitmap2-instance_function).
   - **theory:** Drawing a sub-rectangle of the glow can restore the background under one key or button without redrawing the whole screen.

## Drawing

10. **fact:** Anti-aliasing of primitives is off by default and enabled with `Dc.setAntiAlias(true)`. It is not allowed on a buffer that has a palette. Sources: [Core Topics: Graphics, Anti-Aliasing](https://developer.garmin.com/connect-iq/core-topics/graphics/), [Dc.setAntiAlias](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/Dc.html#setAntiAlias-instance_function).
    - **theory:** Anti-aliased wide lines and circles cost more than plain ones. Garmin publishes no cost figure, so measure before trading the look away.
11. **fact:** Gradients reach a shape only through a `BitmapTexture` set with `setFill` or `setStroke`. Source: [Dc.setFill](https://developer.garmin.com/connect-iq/api-docs/Toybox/Graphics/Dc.html#setFill-instance_function).
    - **fact (this repo):** Drawing lit shapes through textures cost hundreds of milliseconds a shape on the watch. Baking them to pictures fixed the 5 to 8 second first swipe. Source: `tools/lit.py`, PR 16.
12. **fact:** `fillPolygon` takes a point array. It fills convex shapes only (seen in this repo's chart shading, since removed).
    - **theory:** Each call allocates an array and walks its edges. Many small polygons cost more than one picture.
13. **fact:** `onUpdate` runs at a raised rate while `WatchUi.animate` runs. It may run more than once during a system view transition. Source: [View.onUpdate](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/View.html#onUpdate-instance_function).
    - Rule: a screen pushed with `SLIDE_LEFT` or `SLIDE_RIGHT` may be drawn several times while it slides in, so keep its `onUpdate` a blit where possible.
14. **fact:** A complex screen of polygons and text took about 700 ms to draw in one published case, and the system cannot switch apps meanwhile. The advice is to compute in `onLayout` and only draw in `onUpdate`. Source: [How to improve your Connect IQ application performance](https://www.garmin.com/en-US/blog/?p=28140) (Garmin blog, guest author).
15. **theory:** The watch has no "dirty rectangle" of its own: `onUpdate` repaints whatever it draws. `Dc.setClip` limits pixels touched, not the code run. A non-staff post measured 250 ms for a full redraw against 20 ms for a part on an Edge 820 ([thread](https://forums.garmin.com/developer/connect-iq/f/discussion/7427/drawing-performance)).
16. **theory:** Each vector font size is a separate `getVectorFont` load. Fewer sizes means fewer loads, and a size loaded before first use moves its cost off the first draw.

## Memory and allocation

17. **fact:** Monkey C frees an object when its reference count reaches zero, so memory comes back at once. Circular references are never freed, and `weak()` breaks them. Source: [Monkey C: Objects and Memory](https://developer.garmin.com/connect-iq/monkey-c/objects-and-memory/).
    - **theory:** No collector pauses the app, so small allocations in `onUpdate` cost their construction only. That cost is still real for arrays built per frame.
18. **fact:** `System.getSystemStats()` gives `usedMemory`, `freeMemory` and `totalMemory` for the heap. Source: [System.Stats](https://developer.garmin.com/connect-iq/api-docs/Toybox/System/Stats.html).
    - **theory:** The heap stats do not cover the graphics pool. Watch the pool through `OutOfGraphicsMemoryException` and `isCached()`.

## A fast custom page slide

19. **fact:** `WatchUi.Layer` is a buffered surface a view composites automatically. `setX`, `setY` and `setLocation` move it, and it costs memory like a `BufferedBitmap`. Sources: [Core Topics: Views, Drawables and Layers](https://developer.garmin.com/connect-iq/core-topics/user-interface/), [Layer](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi/Layer.html), [Bring Your App to Life with Animation](https://forums.garmin.com/developer/connect-iq/b/news-announcements/posts/bring-your-app-to-life-with-animation).
20. **fact:** `WatchUi.animate` drives a Drawable's property over a period, with easing, and calls back when done. Source: [WatchUi.animate](https://developer.garmin.com/connect-iq/api-docs/Toybox/WatchUi.html#animate-instance_function).
21. Rules for the slide (**theory**, from 1 to 3 and 13):
    - Have both pages ready as pictures before the finger lifts. A slide that first renders two pages starts late by two page draws.
    - Keep a picture of the page on screen, kept current whenever that page redraws. The slide then needs only the arriving page drawn, and that can be drawn ahead in an idle tick.
    - Each frame should only blit the pictures and the still page dots.
    - Two locked full-screen pictures cost 824,464 bytes of pool. Count them against everything else locked.

## Measuring

22. **fact:** Building with `-k` turns on profiling on the watch. A `<appname>.PRF` then lands in `GARMIN/APPS/LOGS`, and the simulator's profiler opens it. Source: [Core Topics: Profiling](https://developer.garmin.com/connect-iq/core-topics/profiling/).
    - Rule: confirm every speed theory here with a profile from the watch. The simulator's times do not carry over to it.
    - Rule: agents never start the simulator, `monkeydo` or `connectiq`, because they put error dialogs on Connor's screen. An agent builds with `-k` and hands the build over. Connor installs it on the watch and opens the `.PRF` in the profiler himself.
23. **fact (this repo):** Simulator, fresh start: Glucose 537 ms. Actions first swipe 1,314 ms, second 189 ms. Keypad first open 639 ms, second 160 ms. Source: hand-over notes for PR 16, harness `bin/perf/Start.mc`.
24. **fact (this repo):** Simulator, fresh start, Glucose at 3 hours with a day of readings: the reading's frame 21 ms, the chart's line 83 ms, the whole chart 493 ms. The glow under the line (three wide layers, a round join at every point) is about 60% of the whole chart, and the line about 20%. The glance's chart took about 190 ms and was drawn again at every redraw before the reading. Source: the opening-order change, `Tests.glucoseOpensFast` and the glance's test of that day, now `Tests.glanceShowsWholeAtOnce`.
    - Rule: the glance and the app open on the saved state's last 3 hours (`recent`), saved beside the whole state. The day is read only when the chart is tapped for more hours, or comes with the phone's answer. Not measured on the watch.
    - Rule: the work ahead (the other page, the next screen's pictures) starts a second after a page settles, not 50 ms, so a tap just after opening is not held behind it. Not measured on the watch.
    - Rule: the home screen draws the reading alone first, then the chart, once. The glance draws everything at its first draw (fact 25). Glucose's and the glance's chart has no glow, shading or round joins (2026-12-20): drawing them in a third frame made the app and the glance stutter as they opened, and held taps off. The data field's chart lost them too on 2027-01-02 (fact 26), and the code for them is gone.
25. **fact (this repo):** Simulator, fresh start, the glance at 3 hours: reading the saved state and setting up the chart take about 1 ms. Before, the first draw (3 to 5 ms) had no chart and the second (24 to 32 ms) added it: 28 to 38 ms in all. With everything in one draw it took 26 to 34 ms. With the simpler chart as well it takes 8 to 11 ms, and a redraw 3 to 4 ms. Source: harmonichq/garmin#51, `Tests.glanceShowsWholeAtOnce`. Not measured on the watch.
    - Rule (2027-01-02, replaces the glance's part of the 2026-12-20 rule): the glance's first draw has the reading, arrow, age and chart together, and nothing is added after it. Connor: "the glance still takes a second to load in and it like flashes the line whenever I swipe to the glance on my watch... have it be like a steady state picture".
    - Rule: while the glance shows, it asks for a draw only when a new state was saved or the reading's age has changed.
    - **fact:** Of the 26 to 34 ms, the curved line was about 11 ms and the 70 target dots about 7 ms. The glance now draws straight lines between the readings and a thin solid line at each target (`GlanceChart`). Connor: "if we need to simplify the glance to make it come out faster, that's fine".
    - Rule: a line to or from a reading out of range takes that reading's colour. Coloured by its middle, as the curve is, a single reading just below 70 showed green.
26. **fact (this repo):** Simulator, the data field's full screen, with a day of readings from the phone (issue 53, `FieldTests.theFullScreenOpensFast`):

    | | Before | After |
    |---|---|---|
    | First draw | 342 ms | 70 ms |
    | Draw after a new state from the phone | 325 to 358 ms | 59 to 61 ms |
    | Draw after the field is laid out again | 355 to 363 ms | 56 to 59 ms |
    | Draw each second, nothing new | 18 ms | 17 ms |

    - The chart's glow, shading and round joins were the cost: the chart took 247 ms with them and 31 ms without.
    - The top light was scaled again at every draw, about 5 ms. It is now scaled once into a picture, and copying that takes about 4.6 ms. In the simulator that saves about 1 ms a second.
    - Reading a state with a day of readings takes 2 ms, and the chart draws as fast from a day as from 3 hours. The field keeps all the phone sends.
    - **theory:** The swipe is faster on the watch too, by an amount the simulator cannot tell. Not measured on the watch.
