import Toybox.Lang;
import Toybox.WatchUi;

// Where the app opens, and what it talks to: the home screen, and the phone through Garmin Connect.
module Start {
    // A test build (`monkeyc -t`) has the made-up phone, and talks only to it, so a test
    // run in the simulator never reaches for a phone. Every other build has Garmin Connect.
    function link() as Link {
        if ($ has :MadeUp) { return new $.MadeUp() as Link; }
        return new GarminLink();
    }

    function views() as [WatchUi.Views, WatchUi.InputDelegates] {
        var v = new HomeView();
        return [v, new HomeDelegate(v)];
    }
}
