import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Opens the Extended screen in place of the dose screen.
function openSplit(dose as Dose) as SplitView {
    var v = new SplitView(dose);
    WatchUi.switchToView(v, new SplitDelegate(v), WatchUi.SLIDE_LEFT);
    return v;
}

// An extended bolus's share now and the time of the rest (design: extended-bolus.md),
// each between its − and +, with the units they come to.
class SplitView extends WatchUi.View {
    // Each row's − and + stand at this height.
    static const ROWS = [106, 224];
    static const LESS_X = 92;
    static const MORE_X = 362;

    var dose as Dose;
    var held as Number or Symbol or Null = null;   // :foot, or 2 x row + 1 for its +, shown held after a tap

    function initialize(dose as Dose) {
        View.initialize();
        self.dose = dose;
    }

    // Its pictures are let go when it closes.
    function onHide() as Void {
        Draw.release(Draw.dosePictures());
        Draw.release(Draw.footPictures());
    }

    // What a tap on a row's − or + sets it to, or null at the end of its range.
    function next(row as Number, up as Boolean) as Number or Null { return row == 0 ? dose.nextShare(up) : dose.nextMinutes(up); }

    function onUpdate(dc as Graphics.Dc) as Void {
        Draw.top(dc, Status.IN_RANGE);
        Draw.text(dc, Draw.R, 34, "Extended", Draw.words(31), Draw.META);
        row(dc, 0, dose.shareNow() + " %", Status.hundredths(dose.partNow()) + " U now");
        row(dc, 1, dose.time(), Status.hundredths(dose.partLater()) + " U later");
        Draw.foot(dc, "Done", :blue, held == :foot);
    }

    private function row(dc as Graphics.Dc, k as Number, value as String, units as String) as Void {
        var y = ROWS[k] as Number;
        Draw.text(dc, Draw.R, y - 14, value, Draw.nums(46), Draw.INK);
        Draw.text(dc, Draw.R, y + 25, units, Draw.words(31), Draw.META);
        for (var up = 0; up < 2; up++) {
            var x = up == 0 ? LESS_X : MORE_X;
            var h = held instanceof Number && held == 2 * k + up;
            var d = h ? Draw.HELD_DROP : 0;
            Draw.button(dc, x - 42, y - 42 + d, h ? Rez.Drawables.B84x84SurfHeld : Rez.Drawables.B84x84Surf);
            Draw.sign(dc, x, y + d, up == 0 ? Draw.MINUS : Draw.PLUS, next(k, up == 1) == null ? Draw.OFF : Draw.held(Draw.INK, h));
        }
    }
}

class SplitDelegate extends WatchUi.BehaviorDelegate {
    var flash as Flash;
    var opened as WatchUi.View or Null = null;   // the dose screen, once Done or Back went there
    private var _view as SplitView;

    function initialize(view as SplitView) {
        BehaviorDelegate.initialize();
        flash = new Flash(method(:hold), method(:tap));
        _view = view;
    }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    function onBack() as Boolean {
        if (opened == null) { opened = openDose(_view.dose, false); }
        return true;
    }

    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var p = event.getCoordinates();
        touch(p[0], p[1]);
        return true;
    }

    // A tap: the control under it shows held for a moment, then the tap acts (see Flash).
    function touch(x as Number, y as Number) as Void { flash.tap(button(x, y), x, y); }

    function hold(id as Object or Null) as Void { _view.held = id as Number or Symbol or Null; }

    // What takes a tap at (x, y): :foot, 2 x row for its −, one more for its +, or null.
    private function button(x as Number, y as Number) as Number or Symbol or Null {
        if (opened != null) { return null; }
        if (Draw.onFoot(x, y)) { return :foot; }
        if (y < 50 || y > 280 || (x > 146 && x < 308)) { return null; }
        var row = y < 165 ? 0 : 1;
        var up = x >= 308;
        return _view.next(row, up) == null ? null : 2 * row + (up ? 1 : 0);
    }

    function tap(x as Number, y as Number) as Boolean {
        var b = button(x, y);
        if (b == :foot) { return onBack(); }
        if (b instanceof Number) {
            var n = _view.next(b / 2, b % 2 == 1) as Number;
            if (b / 2 == 0) { _view.dose.share = n; }
            else { _view.dose.minutes = n; }
            WatchUi.requestUpdate();
        }
        return true;
    }
}
