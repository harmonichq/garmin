import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// One food of a spoken meal (system spec: `meal`), and the line under it.
class Food {
    var name as String;
    var under as String;
    var unsure as Boolean;
    var carbs as Number or Null;   // null with no figures, which is not 0 g

    function initialize(name as String, under as String, unsure as Boolean, carbs as Number or Null) {
        self.name = name;
        self.under = under;
        self.unsure = unsure;
        self.carbs = carbs;
    }
}

// The meal the phone made of what he said.
class Meal {
    var id as String;
    var foods as Array<Food> = [];
    var leftOut as Array<String> = [];
    var total as Number or Null = null;   // null while a food has no figures
    var words as String or Null = null;   // what the phone heard

    function initialize(id as String) { self.id = id; }

    // The phone's `meal`, or null if it is malformed.
    static function read(m as Dictionary) as Meal or Null {
        var meal = new Meal(m["meal"] as String);
        var foods = m["foods"];
        if (!(foods instanceof Array)) { return null; }
        var whole = true;
        for (var i = 0; i < foods.size(); i++) {
            var f = foods[i];
            if (!(f instanceof Dictionary)) { return null; }
            var name = f["name"];
            var under = f["under"];
            var carbs = State.number(f["carbs"]);
            if (!(name instanceof String) || !(under instanceof String)) { return null; }
            if (carbs == null) { whole = false; }
            meal.foods.add(new Food(name, under, f["unsure"] == true, carbs));
        }
        var out = m["leftOut"];
        if (out instanceof Array) {
            for (var i = 0; i < out.size(); i++) { meal.leftOut.add(out[i].toString()); }
        }
        if (whole) { meal.total = State.number(m["total"]); }
        return meal;
    }
}

// Opens the meal in place of the screen before it: listening, or the dose or the save it
// goes back from.
function openMeal(meal as Meal, slide as WatchUi.SlideType) as MealView {
    var v = new MealView(meal);
    WatchUi.switchToView(v, new MealDelegate(v), slide);
    return v;
}

// The meal: its carbs, then each food, what was left out and the words the phone heard,
// which scroll between the total and the two buttons and stop at a whole line.
class MealView extends WatchUi.View {
    // The list's place on the screen.
    const LEFT = 64;
    const RIGHT = 390;
    const TOP = 104;
    const TALL = 214;
    // A line whose middle is this near the list's edge is cut by it.
    const EDGE = 13;

    var meal as Meal;
    var held as Symbol or Null = null;        // :main or :log, shown held after a tap
    var at as Number = 0;                     // how far the list is scrolled
    var stops as Array<Number> = [];          // where it may stop: the top of each food and line
    var last as Number = 0;                   // the last of those, with the end of the list in view
    var dragging as Boolean = false;

    private var _lines as Array<[Number, String, Number, String]> = [];   // [middle, words, colour, grams]
    private var _rules as Array<Number> = [];
    private var _h as Number = 0;             // how tall the list is, with room under its last stop
    private var _since as Number or Null = null;   // System.getTimer() when it showed

    function initialize(meal as Meal) {
        View.initialize();
        self.meal = meal;
    }

    function onShow() as Void { _since = System.getTimer(); }

    // In its first half second its buttons take no tap: Log carbs logs with no other tap.
    function justShown() as Boolean { return tooSoon(_since); }

    // Whether Bolus (:main) or Log carbs (:log) takes a tap.
    function ready(b as Symbol) as Boolean {
        var g = meal.total;
        return g != null && (b == :log ? g > 0 : bolusOffered());
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        if (stops.size() == 0) { lay(dc); }
        Draw.top(dc, Status.IN_RANGE);
        Draw.text(dc, Draw.R, 28, "Meal", Draw.words(31), Draw.META);
        Draw.text(dc, Draw.R, 73, meal.total == null ? "–" : meal.total + " g", Draw.nums(54), Draw.INK);
        list(dc);
        var h = held == :main;
        var on = ready(:main);
        Draw.pair(dc, 0, !on ? Rez.Drawables.B159x56Dark : h ? Rez.Drawables.B159x56BlueHeld : Rez.Drawables.B159x56Blue,
                  phone().snapshot().preBolus != null ? "Finish" : "Bolus", on ? Draw.ON_BLUE : Draw.OFF, h);
        h = held == :log;
        on = ready(:log);
        Draw.pair(dc, 1, !on ? Rez.Drawables.B159x56Dark : h ? Rez.Drawables.B159x56SurfHeld : Rez.Drawables.B159x56Surf,
                  "Log carbs", on ? Draw.INK : Draw.OFF, h);
    }

    // Places every line of the list, once.
    private function lay(dc as Graphics.Dc) as Void {
        var f = Draw.words(31);
        var y = 0;
        for (var i = 0; i < meal.foods.size(); i++) {
            var food = meal.foods[i];
            var none = food.carbs == null;
            var grams = none ? "–" : food.carbs + " g";
            var room = RIGHT - LEFT - 16 - dc.getTextWidthInPixels(grams, f);
            // What he must find on the phone is written out, on two lines if need be.
            var names = none ? Draw.wrap(dc, food.name, f, room).slice(0, 2) : [Draw.cut(dc, food.name, f, room)];
            stops.add(y);
            if (i > 0) { _rules.add(y); }
            for (var k = 0; k < names.size(); k++) { _lines.add([y + 25 + 36 * k, names[k], Draw.INK, k == 0 ? grams : ""]); }
            y += 36 * (names.size() - 1);
            _lines.add([y + 61, none ? "Fix on phone" : Draw.cut(dc, food.under, f, RIGHT - LEFT), none || food.unsure ? Draw.WARN : Draw.META, ""]);
            y += 84;
        }
        if (meal.leftOut.size() > 0) {
            var out = "Left out: ";
            for (var i = 0; i < meal.leftOut.size(); i++) { out += (i == 0 ? "" : ", ") + meal.leftOut[i]; }
            y = say(dc, out, y);
        }
        if (meal.words != null) { y = say(dc, "“" + meal.words + "”", y); }
        while (y - stops[last] > TALL) { last++; }
        last = stops[last];
        _h = last + TALL;
    }

    // Words over the list's whole width, from y; gives where they end.
    private function say(dc as Graphics.Dc, words as String, y as Number) as Number {
        var lines = Draw.wrap(dc, words, Draw.words(31), RIGHT - LEFT);
        _rules.add(y);
        for (var i = 0; i < lines.size(); i++) {
            stops.add(i == 0 ? y : y + 7 + 36 * i);
            _lines.add([y + 25 + 36 * i, lines[i], Draw.META, ""]);
        }
        return y + 16 + 36 * lines.size();
    }

    private function list(dc as Graphics.Dc) as Void {
        var f = Draw.words(31);
        dc.setClip(0, TOP, 454, TALL);
        Draw.pen(dc, 0x3A3631);
        for (var i = 0; i < _rules.size(); i++) { dc.fillRectangle(LEFT, TOP + _rules[i] - at - 1, RIGHT - LEFT, 2); }
        for (var i = 0; i < _lines.size(); i++) {
            var l = _lines[i];
            var y = l[0] - at;
            // Stopped, it shows whole lines only.
            var edge = dragging ? -EDGE : EDGE;
            if (y < edge || y > TALL - edge) { continue; }
            Draw.textAt(dc, LEFT, TOP + y, l[1], f, l[2]);
            Draw.textTo(dc, RIGHT, TOP + y, l[3], f, l[2]);
        }
        dc.clearClip();
        if (last > 0) { rail(dc); }
    }

    // The arc at the right edge: where in the list this is.
    private function rail(dc as Graphics.Dc) as Void {
        Draw.arc(dc, Draw.R, Draw.R, 219, 6, Draw.TRACK, 23, 40);
        var long = 40 * TALL / _h;
        if (long < 8) { long = 8; }
        Draw.arc(dc, Draw.R, Draw.R, 219, 6, Draw.META, 23 - (40 - long) * at / last, long);
    }

    function scroll(to as Number) as Void { at = to < 0 ? 0 : to > last ? last : to; }

    // The nearest place it may stop.
    function settle() as Void {
        var best = 0;
        for (var i = 0; i < stops.size() && stops[i] <= last; i++) {
            if ((stops[i] - at).abs() < (best - at).abs()) { best = stops[i]; }
        }
        at = best;
    }
}

class MealDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    var opened as ResultView or Null = null;   // the screen that took this one's place
    private var _view as MealView;
    private var _from as Number = 0;           // his finger, plus how far the list was scrolled, as he began to drag

    function initialize(view as MealView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // The list follows his finger. A swipe right is still Back, which goes home.
    function onDrag(event as WatchUi.DragEvent) as Boolean {
        drag(event.getType(), event.getCoordinates()[1]);
        return false;
    }

    function drag(type as WatchUi.DragType, y as Number) as Void {
        if (type == WatchUi.DRAG_TYPE_START) { _from = y + _view.at; }
        _view.scroll(_from - y);
        _view.dragging = type != WatchUi.DRAG_TYPE_STOP;
        if (!_view.dragging) { _view.settle(); }
        WatchUi.requestUpdate();
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the button under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(button(x, y), x, y); }

    function hold(id as Object or Null) as Void { _view.held = id as Symbol or Null; }

    // What takes a tap at (x, y): :main, :log or null, where the home screen has them.
    private function button(x as Number, y as Number) as Symbol or Null {
        if (opened != null || y < 331 || y > 400 || _view.justShown()) { return null; }
        var b = x >= Draw.R ? :log : :main;
        return _view.ready(b) ? b : null;
    }

    // Either one saves the meal first, and then asks for its dose or logs it.
    function tap(x as Number, y as Number) as Boolean {
        var b = button(x, y);
        if (b == null) { return true; }
        var a = new Ask(:saving);
        a.meal = _view.meal;
        a.grams = _view.meal.total as Number;
        a.saveFor = b == :log ? :logging : :quoting;
        var v = openResult(a, false);
        v.entry.start(a.grams);
        opened = v;
        return true;
    }
}
