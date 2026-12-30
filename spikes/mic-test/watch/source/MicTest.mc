import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Throwaway test for harmonic-diabetes#430: records ten seconds, sends it to the
// Mic test phone app in pieces, and shows how long everything took.
class MicTestApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }

    function getInitialView() {
        var view = new LogView();
        return [view, new LogDelegate(view, new Test(view))];
    }
}

// The results, as lines he can read out. Newest last; swipe to scroll.
class LogView extends WatchUi.View {
    private var _lines as Array<String> = [];
    private var _top as Number = 0;
    private const ROWS = 9;

    function initialize() { View.initialize(); }

    function say(line as String) as Void {
        System.println(line);
        // Cut to what fits the round screen's middle at Garmin's smallest font.
        while (line.length() > 26) {
            var cut = 26;
            for (var i = 26; i > 14; i--) {
                if ((line.substring(i, i + 1) as String).equals(" ")) { cut = i; break; }
            }
            _lines.add(line.substring(0, cut) as String);
            line = "  " + (line.substring(cut, line.length()) as String);
        }
        _lines.add(line);
        _top = _lines.size() > ROWS ? _lines.size() - ROWS : 0;
        WatchUi.requestUpdate();
    }

    // Replaces the last line, for a count that runs.
    function amend(line as String) as Void {
        if (_lines.size() > 0) { _lines[_lines.size() - 1] = line; }
        WatchUi.requestUpdate();
    }

    // The last line, and the screen moved to start at a line: long words are read from their beginning.
    function mark() as Number { return _lines.size() - 1; }
    function showFrom(line as Number) as Void { _top = line; WatchUi.requestUpdate(); }

    function scroll(by as Number) as Void {
        var last = _lines.size() > ROWS ? _lines.size() - ROWS : 0;
        _top += by;
        if (_top > last) { _top = last; }
        if (_top < 0) { _top = 0; }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var h = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = (dc.getHeight() - ROWS * h) / 2;
        for (var i = _top; i < _lines.size() && i < _top + ROWS; i++) {
            dc.drawText(dc.getWidth() / 2, y, Graphics.FONT_XTINY, _lines[i], Graphics.TEXT_JUSTIFY_CENTER);
            y += h;
        }
    }
}

class LogDelegate extends WatchUi.BehaviorDelegate {
    private var _view as LogView;
    private var _test as Test;

    function initialize(view as LogView, test as Test) {
        BehaviorDelegate.initialize();
        _view = view;
        _test = test;
    }

    function onSelect() as Boolean {
        if (_test.tapped()) { return true; }
        var menu = new WatchUi.Menu2({:title => "Mic test"});
        menu.addItem(new WatchUi.MenuItem("Dictate", "tap to end, 60 s at most", :dictate, null));
        for (var i = 0; i < _test.formats.size(); i++) {
            menu.addItem(new WatchUi.MenuItem("Record 10 s", _test.formats[i][:name] as String, i, null));
        }
        menu.addItem(new WatchUi.MenuItem("Speed test", "same recording, 5 sizes", :speed, null));
        menu.addItem(new WatchUi.MenuItem("Food lists", "0 to 300 foods back", :foods, null));
        WatchUi.pushView(menu, new PickDelegate(_test), WatchUi.SLIDE_UP);
        return true;
    }

    function onNextPage() as Boolean { _view.scroll(5); return true; }
    function onPreviousPage() as Boolean { _view.scroll(-5); return true; }
}

class PickDelegate extends WatchUi.Menu2InputDelegate {
    private var _test as Test;

    function initialize(test as Test) {
        Menu2InputDelegate.initialize();
        _test = test;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        var id = item.getId();
        if (id == :dictate) { _test.dictate(); }
        else if (id == :speed) { _test.speed(); }
        else if (id == :foods) { _test.foodLists(); }
        else { _test.record(id as Number); }
    }
}
