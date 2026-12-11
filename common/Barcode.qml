import QtQuick

// A printed barcode for the digits in `code` (an interleaved, Code-39-like bar
// pattern derived from the digits, plus the digits underneath). It encodes the
// real value it is given (a date, an issue number), not random noise.
Item {
    id: bc

    property string code: "0"
    property real s: 1
    property color ink: "#D8CFB8"

    Pal { id: pal }

    implicitWidth: bars.width
    implicitHeight: bars.height + num.implicitHeight + 2 * s

    // each digit: five bars, widths from its binary pattern (2-of-5 style)
    readonly property var patterns: ["00110", "10001", "01001", "11000", "00101", "10100", "01100", "00011", "10010", "01010"]
    readonly property var seq: {
        const out = [1, 0, 1, 0];                       // start guard
        const ds = code.replace(/[^0-9]/g, "");
        for (let i = 0; i < ds.length; i++) {
            const p = patterns[Number(ds[i])];
            for (let k = 0; k < 5; k++) { out.push(p[k] === "1" ? 3 : 1); out.push(1); }
        }
        out.push(3, 1, 1);                              // stop guard
        return out;
    }

    Row {
        id: bars
        height: 26 * bc.s
        Repeater {
            model: bc.seq
            Rectangle {
                required property int index
                required property int modelData
                width: Math.max(1, modelData * bc.s)
                height: bars.height
                color: index % 2 === 0 ? bc.ink : "transparent"
            }
        }
    }
    Text {
        id: num
        anchors.top: bars.bottom
        anchors.topMargin: 2 * bc.s
        anchors.horizontalCenter: bars.horizontalCenter
        text: bc.code
        color: bc.ink
        font.family: pal.mono
        font.pixelSize: 9 * bc.s
        font.letterSpacing: 2 * bc.s
    }
}
