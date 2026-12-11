import QtQuick

// One spec-sheet row: Japanese label, English label, dot leaders, value.
//   Leader { jp: "温度"; en: "TEMP"; value: "54°C"; width: 360 }
Item {
    id: row

    property real s: 1
    property string jp: ""
    property string en: ""
    property string value: ""
    property color valueColor: pal.amberInk
    property color labelColor: pal.grey
    property color leaderColor: pal.greyLo
    property real size: 11

    Pal { id: pal }

    implicitHeight: Math.max(l1.implicitHeight, v.implicitHeight)
    height: implicitHeight

    Row {
        id: labels
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5 * row.s
        Text { id: l1; visible: row.jp !== ""; text: row.jp; color: row.labelColor
               font.family: pal.gothic; font.pixelSize: row.size * row.s; anchors.verticalCenter: parent.verticalCenter }
        Text { text: row.en; color: row.labelColor; opacity: 0.85
               font.family: pal.mono; font.pixelSize: (row.size - 1.5) * row.s; font.letterSpacing: 0.6 * row.s
               anchors.verticalCenter: parent.verticalCenter }
    }
    // dot leaders fill the gap, clipped between the labels and the value
    Item {
        anchors.left: labels.right; anchors.leftMargin: 6 * row.s
        anchors.right: v.left; anchors.rightMargin: 6 * row.s
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2 * row.s
        height: dots.implicitHeight
        clip: true
        Text { id: dots; text: "· · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · · ·"
               color: row.leaderColor; font.family: pal.mono; font.pixelSize: (row.size - 2) * row.s }
    }
    Text {
        id: v
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: row.value
        color: row.valueColor
        font.family: pal.mono
        font.pixelSize: row.size * row.s
        font.weight: Font.Medium
    }
}
