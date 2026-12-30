import Toybox.Lang;

// The carbs typed on a keypad, or how many candies: numbers that "+" adds together, as
// "45+20".
class Entry {
    var counts as Boolean = false;   // it is how many candies, not grams

    // "120+120 g" is the longest amount that fits its row at 54 px.
    const MAX_CHARS = 7;
    const MAX_DIGITS = 3;

    private var _text as String = "";
    private var _fresh as Boolean = false;   // it holds an amount he has not typed over yet

    // The amount on screen, for the first digit to replace.
    function start(grams as Number) as Void {
        _text = grams.toString();
        _fresh = true;
    }

    // key: "0" to "9", "+", or "<" for backspace.
    function press(key as String) as Void {
        if (_fresh && !key.equals("<") && !key.equals("+")) { _text = ""; }
        _fresh = false;
        var n = _text.length();
        if (key.equals("<")) {
            if (n > 0) { _text = _text.substring(0, n - 1) as String; }
            return;
        }
        if (n >= MAX_CHARS) { return; }
        var term = lastTerm();
        if (key.equals("+")) {
            if (term.length() > 0) { _text += "+"; }
            return;
        }
        if (key.equals("0") && term.length() == 0) { return; }
        if (term.length() >= (counts ? 2 : MAX_DIGITS)) { return; }
        _text += key;
    }

    // What the amount row shows, as "45+20 g", or "8+4" candies.
    function text() as String {
        return (_text.length() == 0 ? "0" : _text) + (counts ? "" : " g");
    }

    function empty() as Boolean { return _text.length() == 0; }

    // The sum: grams, or how many candies.
    function grams() as Number {
        var sum = 0;
        var term = 0;
        var chars = _text.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] == '+') {
                sum += term;
                term = 0;
            } else {
                term = term * 10 + (chars[i].toNumber() - '0'.toNumber());
            }
        }
        return sum + term;
    }

    private function lastTerm() as String {
        var at = _text.length();
        var chars = _text.toCharArray();
        while (at > 0 && chars[at - 1] != '+') { at -= 1; }
        return _text.substring(at, _text.length()) as String;
    }
}

// The units typed on a keypad, as "6.25".
class UnitsEntry {
    private var _text as String = "";
    private var _fresh as Boolean = false;   // it holds the dose he has not typed over yet

    // The dose on screen, in hundredths, for the first key to replace.
    function start(hundredths as Number) as Void {
        _text = Status.hundredths(hundredths);
        _fresh = true;
    }

    // key: "0" to "9", "+" for the decimal point, whose place it has, or "<" for backspace.
    function press(key as String) as Void {
        if (key.equals("<")) {
            if (_text.length() > 0) { _text = _text.substring(0, _text.length() - 1) as String; }
            _fresh = false;
            return;
        }
        if (_fresh) { _text = ""; }
        _fresh = false;
        var dot = _text.find(".");
        if (key.equals("+")) {
            if (dot == null) { _text = (_text.length() == 0 ? "0" : _text) + "."; }
            return;
        }
        if (dot == null ? _text.length() >= 3 : _text.length() - dot > 2) { return; }
        _text = (_text.equals("0") ? "" : _text) + key;
    }

    function typed() as Boolean { return !_fresh; }

    function text() as String { return (_text.length() == 0 ? "0" : _text) + " U"; }

    function hundredths() as Number {
        var dot = _text.find(".");
        var whole = dot == null ? _text : _text.substring(0, dot) as String;
        var part = dot == null ? "" : _text.substring(dot + 1, _text.length()) as String;
        while (part.length() < 2) { part += "0"; }
        var n = whole.toNumber();
        return (n == null ? 0 : n * 100) + (part.toNumber() as Number);
    }
}
