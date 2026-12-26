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

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var p = $.phone();
        p.onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        p.refresh();
        _asking = new Timer.Timer();
        (_asking as Timer.Timer).start(method(:stillOpen), 60000, true);
        return Start.views();
    }

    // Closed, the listener keeps each state. The background stops here too; only the
    // opened app has a phone.
    function onStop(state as Dictionary or Null) as Void {
        if (phone != null) { (phone as Phone).close(); }
    }

    function stillOpen() as Void {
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
