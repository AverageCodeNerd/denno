import QtQuick

// A printed sheet: a flat fill with a hard offset shadow (no blur), a 1px
// border, film grain and faint scanlines baked from two small tiles, optional
// crop marks, and an index tab that sticks out of the top edge.
//
//   Sheet { tone: "dark" | "paper" | "amber"; tab: "仕様書"; tabEn: "SPEC SHEET" }
// Put content inside; it is laid over the surface. Static: costs nothing to
// keep on screen.
Item {
    id: sheet

    property real s: 1
    property string tone: "dark"           // dark | paper | amber
    property string tab: ""
    property string tabEn: ""
    property string tabNo: ""
    property bool marks: false
    property real shadowX: 5
    property real shadowY: 5
    property color shadowColor: pal.sumi
    property real grainOpacity: tone === "paper" ? 0.18 : 0.15
    property bool distress: true           // a second, finer grain pass over the content
    property bool tape: false              // two strips of masking tape at the top corners
    default property alias content: inner.data
    readonly property alias inner: inner
    readonly property real tabH: tab !== "" ? 20 * s : 0

    readonly property color fill: tone === "paper" ? pal.paper : tone === "amber" ? pal.amber : pal.coal
    readonly property color ink: tone === "dark" ? pal.paper : pal.sumi
    readonly property color edge: tone === "dark" ? Qt.rgba(pal.paper.r, pal.paper.g, pal.paper.b, 0.30) : pal.sumi

    Pal { id: pal }

    // hard shadow, offset like a paste-up
    Rectangle {
        x: sheet.shadowX * sheet.s; y: sheet.tabH + sheet.shadowY * sheet.s
        width: parent.width; height: parent.height - sheet.tabH
        color: sheet.shadowColor
        opacity: 0.92
    }
    Rectangle {
        id: face
        y: sheet.tabH
        width: parent.width; height: parent.height - sheet.tabH
        color: sheet.fill
        opacity: sheet.tone === "dark" ? 0.93 : 1
        border.width: Math.max(1, sheet.s)
        border.color: sheet.edge
    }
    Image {
        anchors.fill: face
        anchors.margins: 1
        source: Qt.resolvedUrl("../assets/grain.png")
        fillMode: Image.Tile
        opacity: sheet.grainOpacity
        smooth: false
    }
    Image {
        anchors.fill: face
        anchors.margins: 1
        source: Qt.resolvedUrl("../assets/scan.png")
        fillMode: Image.Tile
        opacity: sheet.tone === "dark" ? 0.22 : 0.08
        smooth: false
    }

    // index tab: a red number, then the Japanese title on an amber block,
    // then the English label in mono
    Row {
        visible: sheet.tab !== ""
        x: 10 * sheet.s
        height: sheet.tabH
        Rectangle {
            visible: sheet.tabNo !== ""
            width: no.implicitWidth + 10 * sheet.s; height: parent.height
            color: pal.red
            Text { id: no; anchors.centerIn: parent; text: sheet.tabNo; color: pal.paperHi
                   font.family: pal.mono; font.pixelSize: 10.5 * sheet.s; font.bold: true }
        }
        Rectangle {
            width: tj.implicitWidth + te.implicitWidth + 20 * sheet.s; height: parent.height
            color: pal.amber
            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 6 * sheet.s
                spacing: 6 * sheet.s
                Text { id: tj; anchors.verticalCenter: parent.verticalCenter; text: sheet.tab; color: pal.sumi
                       font.family: pal.gothic; font.pixelSize: 12 * sheet.s; font.weight: Font.Black }
                Text { id: te; anchors.verticalCenter: parent.verticalCenter; text: sheet.tabEn; color: pal.sumi
                       font.family: pal.mono; font.pixelSize: 9.5 * sheet.s; font.letterSpacing: 1.2 * sheet.s; font.bold: true }
            }
        }
    }

    // crop marks just outside the corners
    Repeater {
        model: sheet.marks ? 4 : 0
        Item {
            id: mk
            required property int index
            readonly property real cx: index % 2 === 1 ? sheet.width : 0
            readonly property real cy: index >= 2 ? sheet.height : sheet.tabH
            readonly property real dx: index % 2 === 1 ? 1 : -1
            readonly property real dy: index >= 2 ? 1 : -1
            readonly property real g: 5 * sheet.s
            readonly property real l: 12 * sheet.s
            Rectangle { color: pal.greyLo; height: 1; width: mk.l
                        x: mk.dx > 0 ? mk.cx + mk.g : mk.cx - mk.g - mk.l; y: mk.cy }
            Rectangle { color: pal.greyLo; width: 1; height: mk.l
                        x: mk.cx; y: mk.dy > 0 ? mk.cy + mk.g : mk.cy - mk.g - mk.l }
        }
    }

    Item {
        id: inner
        y: sheet.tabH
        width: parent.width; height: parent.height - sheet.tabH
    }

    // distress: the same grain printed again over the text, very lightly, so
    // the type picks up specks the way photocopied type does
    Image {
        visible: sheet.distress
        anchors.fill: face
        source: Qt.resolvedUrl("../assets/grain.png")
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignRight
        verticalAlignment: Image.AlignBottom
        opacity: sheet.tone === "paper" ? 0.10 : 0.07
        smooth: false
    }

    // masking tape holding the sheet to the desk
    Repeater {
        model: sheet.tape ? 2 : 0
        Rectangle {
            required property int index
            width: 64 * sheet.s; height: 18 * sheet.s
            // top-right and bottom-left, clear of the index tab
            x: index === 0 ? -20 * sheet.s : sheet.width - width + 18 * sheet.s
            y: index === 0 ? sheet.height - 10 * sheet.s : sheet.tabH - 8 * sheet.s
            rotation: index === 0 ? 30 : 28
            color: Qt.rgba(pal.paperHi.r, pal.paperHi.g, pal.paperHi.b, 0.55)
            border.width: 0
            Image { anchors.fill: parent; source: Qt.resolvedUrl("../assets/grain.png"); fillMode: Image.Tile; opacity: 0.25; smooth: false }
        }
    }
}
