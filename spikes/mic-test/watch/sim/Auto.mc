import Toybox.Application;
import Toybox.Lang;
import Toybox.StringUtil;

// The simulator build runs every step by itself. It sends ten seconds made on the Mac
// (`say`, Opus at 16 kbit/s) in place of a recording: recording in the simulator needs
// macOS's leave to use the Mac's microphone, and holds the simulator until it is given.
const AUTO as Boolean = true;

function madeUpSpeech() as Array<ByteArray> {
    var pieces = [] as Array<ByteArray>;
    var text = Application.loadResource(Rez.JsonData.Speech) as Array<String>;
    for (var i = 0; i < text.size(); i++) {
        pieces.add(StringUtil.convertEncodedString(text[i], {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
            :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
        }) as ByteArray);
    }
    return pieces;
}
