import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

const GRAMS = "Grams";

// The list over Log carbs' keypad: his candies and Grams, in the watch's own menu, with a
// tick on the one chosen.
function openCandies(pad as PadView) as Void {
    WatchUi.pushView(candyMenu(pad), new CandyListDelegate(pad), WatchUi.SLIDE_UP);
}

function candyMenu(pad as PadView) as WatchUi.Menu2 {
    var menu = new WatchUi.Menu2({:title => "Log carbs"});
    var n = pad.candies.size();
    for (var i = 0; i <= n; i++) {
        var c = i < n ? pad.candies[i] : null;
        var name = c == null ? GRAMS : c.name;
        if (c == pad.candy) {
            menu.addItem(new WatchUi.IconMenuItem(name, null, c, new Ticked(), {:alignment => WatchUi.MenuItem.MENU_ITEM_LABEL_ALIGN_RIGHT}));
        } else {
            menu.addItem(new WatchUi.MenuItem(name, null, c, null));
        }
    }
    return menu;
}

class Ticked extends WatchUi.Drawable {
    function initialize() { Drawable.initialize({:width => 32, :height => 32}); }

    function draw(dc as Graphics.Dc) as Void { Draw.sign(dc, dc.getWidth() / 2, dc.getHeight() / 2, Draw.CHECKED, Draw.MEAL); }
}

class CandyListDelegate extends WatchUi.Menu2InputDelegate {
    private var _pad as PadView;

    function initialize(pad as PadView) {
        Menu2InputDelegate.initialize();
        _pad = pad;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        _pad.choose(item.getId() as Candy or Null);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
