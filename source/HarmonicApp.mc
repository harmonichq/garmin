import Toybox.Application;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The app runs in three ways: opened, with its screens; in the background, where the
// watch wakes it for each message from the phone while it is closed (see Listener); and
// as its glance in Garmin's glance list (see Glance). The background and the glance have
// only the code marked for them, so the phone and the chart are made on first use, by
// the opened app. The listener runs only while the app is closed (see GarminLink).
(:background :glance)
class HarmonicApp extends Application.AppBase {
    var phone as Phone or Null = null;
    var chart as HomeChart or Null = null;
    // What Open on the phone's notification asked for (Asks.BOLUS or Asks.CARBS), as the
    // phone says (Phone.heard): the home screen opens it when it next shows.
    var wanted as String or Null = null;
    private var _asking as Timer.Timer or Null = null;
    private var _left as Speech or Null = null;   // the recording endLater() ends

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var p = $.phone();
        p.onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        p.refresh();
        every(60000);
        return Start.views();
    }

    // Closed, the listener keeps each state. The background stops here too; only the
    // opened app has a phone.
    function onStop(state as Dictionary or Null) as Void {
        if (phone != null) { (phone as Phone).close(); }
    }

    // Runs stillOpen() every so many ms.
    private function every(ms as Number) as Void {
        if (_asking == null) { _asking = new Timer.Timer(); }
        var t = _asking as Timer.Timer;
        t.stop();
        t.start(method(:stillOpen), ms, true);
    }

    // He left a recording before the watch said it was over: it is taken as over after
    // Speech.ENDS_MS. This timer waits, as only three may run and the screens need the rest.
    function endLater(speech as Speech) as Void {
        _left = speech;
        every(Speech.ENDS_MS);
    }

    function stillOpen() as Void {
        if (_left != null) {
            (_left as Speech).onComplete();
            _left = null;
            every(60000);
        }
        $.phone().stillOpen(Time.now().value());
        WatchUi.requestUpdate();   // a reading's age is on most screens, and no state may come
    }

    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new Glance()];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new Listener()];
    }
}

(:background)
function app() as HarmonicApp {
    return Application.getApp() as HarmonicApp;
}

function phone() as Phone {
    var a = app();
    if (a.phone == null) { a.phone = new Phone(Start.link()); }
    return a.phone as Phone;
}

function chart() as HomeChart {
    var a = app();
    if (a.chart == null) { a.chart = new HomeChart(); }
    return a.chart as HomeChart;
}
