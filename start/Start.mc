import Toybox.Lang;
import Toybox.WatchUi;

// Where the app opens: Glucose, with the made-up phone set from the app's settings.
module Start {
    function views(phone as Phone) as [WatchUi.Views, WatchUi.InputDelegates] {
        phone.useSettings();
        return [new GlucoseView(), new PageDelegate(0, null)];
    }
}
