import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class HarmonicApp extends Application.AppBase {
    var phone as Phone;
    var chart as Chart;
    private var _asking as Timer.Timer or Null = null;

    function initialize() {
        AppBase.initialize();
        phone = new Phone(Start.link());
        chart = new Chart();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        phone.onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        phone.refresh();
        _asking = new Timer.Timer();
        (_asking as Timer.Timer).start(method(:stillOpen), 60000, true);
        return Start.views();
    }

    function stillOpen() as Void {
        phone.stillOpen(Time.now().value());
    }
}

function app() as HarmonicApp {
    return Application.getApp() as HarmonicApp;
}
