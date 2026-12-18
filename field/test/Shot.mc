import Toybox.Lang;

// Which cell and state the test build's screen shows. tools/field_evidence.py writes its
// own in place of this one; this one shows the field itself, in range.
(:test)
module Shot {
    const SHOW = false;
    const STATE = "inRange";
    const CELLS = [[0, 0, 454, 454]];
    const INDEX = 0;
    const FLAGS = 15;
}
