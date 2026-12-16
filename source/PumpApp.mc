import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Build skeleton only. The watch UI is designed through /ui-craft before any screens land here.
class PumpApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new WatchUi.View()];
    }
}
