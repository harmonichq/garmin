import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Listens at once, over the home screen, if the phone can. With the phone's microphone off
// it has the phone ask him for it.
function openListen() as ListenView {
    var v = new ListenView();
    v.speech.start();
    if (v.speech.step == :mic) { phone().askMic(); }
    WatchUi.pushView(v, new ListenDelegate(v), WatchUi.SLIDE_LEFT);
    return v;
}

// A sentence being said and worked out: Starting until the watch has sound, Talk now with
// Done, and Working, with the words once the phone has heard them. Then it moves on to the
// meal, or says what went wrong, with Try again, which listens again.
class ListenView extends WatchUi.View {
    var speech as Speech = new Speech();
    var next as MealView or Null = null;   // the meal this screen moved on to
    var held as Boolean = false;           // the button shows held after a tap

    private var _shown as Boolean = false;
    private var _lines as Array<String> = [];   // the words the phone heard, as drawn

    function initialize() { View.initialize(); }

    function onShow() as Void {
        _shown = true;
        speech.onChange = method(:changed);
        changed();
    }

    // Its pictures are let go when it closes.
    function onHide() as Void {
        _shown = false;
        Draw.release(Draw.resultPictures());
        Draw.release(Draw.footPictures());
    }

    function again() as Void {
        speech = new Speech();
        _lines = [];
        speech.onChange = method(:changed);
        speech.start();
        WatchUi.requestUpdate();
    }

    function changed() as Void {
        if (_shown && next == null && speech.step == :ready) { next = openMeal(speech.meal as Meal, WatchUi.SLIDE_LEFT); }
        WatchUi.requestUpdate();
    }

    // The word on its button: Done, Try again, or null without one.
    function button() as String or Null {
        var k = speech.step;
        return k == :talking ? "Done" : k == :starting || k == :working || k == :ready || k == :dropped ? null : "Try again";
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        var k = speech.step;
        var now = System.getTimer();
        var turn = 90 - now / Speech.TICK_MS * 24 % 360;
        if (k == :starting) {
            Draw.ring(dc, Draw.META, turn, 108);
            Draw.sign(dc, Draw.R, 154, Draw.MIC, Draw.META);
            Draw.text(dc, Draw.R, 256, "Starting", Draw.words(31), Draw.META);
        } else if (k == :talking) {
            Draw.ring(dc, Draw.BLUE, 90, (now - speech.since) * 360 / Speech.LONGEST_MS);
            Draw.sign(dc, Draw.R, 154, Draw.MIC, Draw.BLUE);
            Draw.text(dc, Draw.R, 256, "Talk now", Draw.words(42), Draw.INK);
        } else if (k == :working || k == :ready) {
            Draw.ring(dc, Draw.MEAL, turn, 108);
            Draw.carbs(dc, Draw.R, 154, true);
            heard(dc);
        } else {
            Draw.badge(dc, 52, k == :open || k == :mic ? :bang : :question);
            var long = k == :noAnswer || k == :open;
            Draw.text(dc, Draw.R, 200, k == :nothing ? "Nothing heard" : k == :noFood ? "No food found" : k == :noAnswer ? NO_PHONE
                                       : k == :open ? "Open Harmonic on phone" : "Microphone off", Draw.words(long ? 35 : 42), Draw.INK);
            if (k == :mic) { Draw.text(dc, Draw.R, 258, "Allow it on phone", Draw.words(31), Draw.WARN); }
        }
        var b = button();
        if (b != null) { Draw.foot(dc, b, :blue, held); }
    }

    // The words the phone heard, up to four lines of them, or Working until they are in.
    private function heard(dc as Graphics.Dc) as Void {
        var f = Draw.words(31);
        if (speech.words == null) {
            Draw.text(dc, Draw.R, 256, "Working", f, Draw.META);
            return;
        }
        if (_lines.size() == 0) {
            _lines = Draw.wrap(dc, "“" + speech.words + "”", f, 356);
            if (_lines.size() > 4) { _lines = _lines.slice(0, 3).add(Draw.cut(dc, _lines[3] + "…", f, 300)); }
        }
        for (var i = 0; i < _lines.size(); i++) { Draw.text(dc, Draw.R, 242 + i * 38, _lines[i], f, Draw.META); }
    }
}

class ListenDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    private var _view as ListenView;

    function initialize(view as ListenView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    // Back goes home.
    function onBack() as Boolean {
        _view.speech.leave();
        return false;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the button shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(takes(x, y) ? true : null, x, y); }

    function hold(id as Object or Null) as Void { _view.held = id != null; }

    private function takes(x as Number, y as Number) as Boolean { return _view.button() != null && Draw.onFoot(x, y); }

    function tap(x as Number, y as Number) as Boolean {
        if (takes(x, y)) {
            if (_view.speech.step == :talking) { _view.speech.done(); }
            else { _view.again(); }
        }
        return true;
    }
}
