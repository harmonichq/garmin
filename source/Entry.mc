import Toybox.Lang;

// The carbs typed on a keypad: numbers that "+" adds together, as "45+20".
class Entry {
    // "120+120 g" is the longest amount that fits its row at 54 px.
    const MAX_CHARS = 7;
    const MAX_DIGITS = 3;

    private var _text as String = "";

    // key: "0" to "9", "+", or "<" for backspace.
    function press(key as String) as Void {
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
        if (term.length() >= MAX_DIGITS) { return; }
        _text += key;
    }

    // What the amount row shows, as "45+20 g".
    function text() as String {
        return (_text.length() == 0 ? "0" : _text) + " g";
    }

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

// The units on Bolus's second step, held in whole hundredths: the quote as the phone sent
// it, adjusted a hundredth at a time.
class Dose {
    // The t:slim X2's largest single bolus. The pump's limit is the only one (system spec, rule 6).
    const MAX_HUNDREDTHS = 2500;
    // The pump's smallest bolus, 0.05 U: the phone answers notSent under it, and - stops at it.
    const MIN_HUNDREDTHS = 5;

    private var _hundredths as Number;

    function initialize(hundredths as Number) {
        _hundredths = clamp(hundredths);
    }

    function plus() as Void { _hundredths = clamp(_hundredths + 1); }

    function minus() as Void {
        if (_hundredths > MIN_HUNDREDTHS) { _hundredths -= 1; }
    }

    function hundredths() as Number { return _hundredths; }

    function text() as String { return Status.hundredths(_hundredths); }

    // Deliver does nothing under the pump's smallest bolus.
    function deliverable() as Boolean { return _hundredths >= MIN_HUNDREDTHS; }

    private function clamp(t as Number) as Number {
        return t < 0 ? 0 : t > MAX_HUNDREDTHS ? MAX_HUNDREDTHS : t;
    }
}
