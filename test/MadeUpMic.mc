import Toybox.Lang;

// The made-up microphone: a test plays its sound with hears() and ends(). It counts what
// is asked of it.
(:test)
class MadeUpMic {
    var on as Boolean = false;
    var buzzes as Number = 0;
    var lights as Number = 0;

    private var _to as Speech or Null = null;

    function initialize() {}

    function listen(to as Speech) as Void {
        _to = to;
        on = true;
    }

    function stop() as Void { on = false; }

    function buzz() as Void { buzzes++; }

    function light() as Void { lights++; }

    // A block of `size` bytes, each of them `value`.
    function hears(size as Number, value as Number) as Void {
        var block = new [size]b;
        for (var i = 0; i < size; i++) { block[i] = value; }
        (_to as Speech).onData(block);
    }

    // The watch says the recording is over.
    function ends() as Void { (_to as Speech).onComplete(); }
}
