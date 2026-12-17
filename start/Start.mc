import Toybox.Lang;
import Toybox.WatchUi;

// Where the app opens, and what it talks to: Glucose, and the phone through Garmin Connect.
module Start {
    function link() as Link {
        return new GarminLink();
    }

    function views() as [WatchUi.Views, WatchUi.InputDelegates] {
        return [new GlucoseView(), new PageDelegate(0, null)];
    }
}
