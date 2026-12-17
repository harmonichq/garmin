import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Touch-down on the watch: a tap arrives only once the finger lifts, and a drag only
// once it moves, so neither can show a control held while it is touched. Garmin's
// Selectables can: the watch marks one highlighted as the finger lands on it and tells
// the delegate. Each screen lays an invisible Selectable over each of its controls,
// and its delegate turns that into its held look (pressed look A); the screen draws
// everything itself.
module Press {
    // Invisible Selectables over these rectangles, [x, y, width, height].
    function zones(rects as Array<[Number, Number, Number, Number]>) as Array<WatchUi.Drawable> {
        var out = [] as Array<WatchUi.Drawable>;
        var clear = Graphics.COLOR_TRANSPARENT;
        for (var i = 0; i < rects.size(); i++) {
            var r = rects[i];
            out.add(new WatchUi.Selectable({:locX => r[0], :locY => r[1], :width => r[2], :height => r[3],
                :stateDefault => clear, :stateHighlighted => clear, :stateSelected => clear, :stateDisabled => clear}));
        }
        return out;
    }

    // [x, y, down] for a Selectable's change: its centre, and whether the finger is on
    // it. Once tapped, it is set back to its default state, ready to be held again.
    function at(event as WatchUi.SelectableEvent) as [Number, Number, Boolean] {
        var s = event.getInstance();
        var state = s.getState();
        if (state == :stateSelected) { s.setState(:stateDefault); }
        return [(s.locX + s.width / 2).toNumber(), (s.locY + s.height / 2).toNumber(), state == :stateHighlighted];
    }
}
