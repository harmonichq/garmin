import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HarmonicApp extends Application.AppBase {
    var phone as Phone;
    var chart as Chart;

    function initialize() {
        AppBase.initialize();
        phone = new Phone(Start.link());
        chart = new Chart();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        phone.onChange = new Lang.Method(WatchUi, :requestUpdate) as Method() as Void;
        phone.refresh();
        return Start.views();
    }
}

function app() as HarmonicApp {
    return Application.getApp() as HarmonicApp;
}
