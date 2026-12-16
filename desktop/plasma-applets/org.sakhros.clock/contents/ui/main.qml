// ساعة صخر - the panel clock, in one line.
//
// Why this exists at all: Plasma's own digitalclock drew the time twice on our image, "1:31 PM" over "١:٣١ م", and
// neither showDate nor LC_TIME changed it (measured on the c41f6a0 and 8a6326d images at 1280x800, one clock applet
// in the containment). Rather than keep guessing at another widget's configuration, we ship the widget: one row, the
// time only, and the digits written by this file so they are Arabic-Indic in an Arabic session and Latin otherwise.
//
// Measured on the b8ae315 image: the panel was ours and held this applet, and the applet drew nothing - an empty
// circle where the time belongs. plasmashell said why, and it was not the drawing code:
//   kf.plasma.quick: error when loading applet "org.sakhros.clock" - "This widget was written for an older unknown
//   version of Plasma and is incompatible with Plasma 6."
// Plasma 6 refuses an applet whose metadata does not declare its API version, so metadata.json now carries
// X-Plasma-API-Minimum-Version 6.0, and the root here is PlasmoidItem, which is the shape Plasma 6 loads, instead of
// a bare Item.
//
// Measured on the 4dc997b desktop frame: the time read ٤:١٥ and the meridiem marker was clipped at the panel's
// right edge, because the slot was only 12px wider than the text. The padding is 30px so the marker has room.
//
// The digits are mapped here rather than taken from Qt's locale data on purpose: Qt renders ar_EG times in Latin
// digits on this image, which is the defect being fixed, so the mapping cannot be delegated back to it.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property var arabicDigits: ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    // True when the session's language is Arabic, which is when the digits must be Arabic-Indic.
    readonly property bool arabicSession: Qt.locale().language === "ar"

    property var now: new Date()

    function localise(numberString) {
        if (!root.arabicSession) {
            return numberString
        }
        var out = ""
        for (var i = 0; i < numberString.length; ++i) {
            var c = numberString.charAt(i)
            out += (c >= "0" && c <= "9") ? root.arabicDigits[parseInt(c, 10)] : c
        }
        return out
    }

    function twoDigits(n) {
        return n < 10 ? "0" + n : "" + n
    }

    // 12-hour time with the Arabic meridiem marker, on one line: "١:٣١ م".
    function timeText() {
        var hours = root.now.getHours()
        var meridiem = hours < 12 ? "ص" : "م"
        var hours12 = hours % 12
        if (hours12 === 0) {
            hours12 = 12
        }
        return root.localise("" + hours12) + ":" + root.localise(root.twoDigits(root.now.getMinutes())) + " " + meridiem
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    compactRepresentation: Text {
        text: root.timeText()
        color: "#f7f8f9"
        font.pixelSize: 13
        verticalAlignment: Text.AlignVCenter
        Layout.minimumWidth: implicitWidth + 30
        Layout.preferredWidth: implicitWidth + 30
    }

    fullRepresentation: compactRepresentation
}
