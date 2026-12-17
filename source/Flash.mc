import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// A tap's pressed look (design page, pressed look A). Connect IQ sends nothing when a
// finger lands, only a tap once it lifts, so the look follows the tap: the control shows
// held at once, for MS, then the tap acts and the control shows normal again. A second
// tap meanwhile acts the first at once, so fast typing loses and delays nothing.
class Flash {
    const MS = 120;

    private var _hold as Method(id as Object or Null) as Void;
    private var _act as Method(x as Number, y as Number) as Boolean;
    private var _timer as Timer.Timer or Null = null;
    private var _x as Number or Null = null;   // the tap waiting to act
    private var _y as Number = 0;

    // hold shows a control held (null: none); act is what a tap at (x, y) does.
    function initialize(hold as Method(id as Object or Null) as Void, act as Method(x as Number, y as Number) as Boolean) {
        _hold = hold;
        _act = act;
    }

    // A tap at (x, y) on control id; null for a tap on no control, which acts at once.
    function tap(id as Object or Null, x as Number, y as Number) as Void {
        done();
        if (id == null) {
            _act.invoke(x, y);
            return;
        }
        _x = x;
        _y = y;
        _hold.invoke(id);
        WatchUi.requestUpdate();
        if (_timer == null) { _timer = new Timer.Timer(); }
        (_timer as Timer.Timer).start(method(:done), MS, false);
    }

    // The waiting tap acts now, and its control shows normal.
    function done() as Void {
        var x = _x;
        if (x == null) { return; }
        _x = null;
        if (_timer != null) { (_timer as Timer.Timer).stop(); }
        _hold.invoke(null);
        _act.invoke(x, _y);
        WatchUi.requestUpdate();
    }
}
