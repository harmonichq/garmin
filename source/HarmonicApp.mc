import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// The app runs in two ways: opened, with its screens, and in the background, where the
// watch wakes it for each message from the phone while it is closed (see Listener). The
// background has only the code marked for it, so the phone and the chart are made on
// first use, by the opened app. The listener is registered only while the app is closed:
// registered, the watch hands it every phone message, open or not, and the open app
// hears none.
(:background)
class HarmonicApp extends Application.AppBase {
    var phone as Phone or Null = null;
    var chart as Chart or Null = null;
    private var _asking as Timer.Timer or Null = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        listenOpen();
        var p = $.phone();
        p.onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        p.refresh();
        _asking = new Timer.Timer();
        (_asking as Timer.Timer).start(method(:stillOpen), 60000, true);
        return Start.views();
    }

    // While open the app hears the phone itself (see GarminLink).
    function listenOpen() as Void {
        Background.deletePhoneAppMessageEvent();
    }

    // Closed, the listener keeps each state. The background stops here too; only the
    // opened app has a phone.
    function onStop(state as Dictionary or Null) as Void {
        if (phone != null) { Background.registerForPhoneAppMessageEvent(); }
    }

    function stillOpen() as Void {
        $.phone().stillOpen(Time.now().value());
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

function chart() as Chart {
    var a = app();
    if (a.chart == null) { a.chart = new Chart(); }
    return a.chart as Chart;
}
