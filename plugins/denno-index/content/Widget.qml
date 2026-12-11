pragma ComponentBehavior: Bound

import QtQuick

// 目次 CONTENTS: the magazine's contents page, which is also a launcher. Each
// numbered entry opens something (hover highlights it the way an old menu
// does, a click runs it). Then 今月, this month as a wall-calendar grid, and
// 奥付, the colophon: who publishes this machine and on what press.
Item {
    id: root

    property var pluginApi
    property var screen
    property bool active: false
    property string density: "compact"
    property real s: 1
    property real widthBudget: 0
    property bool open: false
    property real reveal: 0
    property bool tabActive: false
    signal requestClose()

    readonly property var svc: pluginApi ? pluginApi.mainInstance : null

    Pal { id: pal }
    visible: pal.shows(root.screen)

    readonly property real pad: 12 * s
    readonly property real cw: implicitWidth - 2 * pad
    implicitWidth: 312 * s
    implicitHeight: sheet.tabH + body.implicitHeight + 2 * pad

    Sheet {
        id: sheet
        anchors.fill: parent
        s: root.s
        tab: "目次"
        tabEn: "CONTENTS"
        tabNo: "01"
        marks: true

        // a thick red rule down the left edge, like a section bleed
        Rectangle { x: 0; y: 0; width: 4 * root.s; height: parent.height - sheet.tabH; color: pal.red; parent: sheet.inner }

        Column {
            id: body
            x: root.pad + 4 * root.s; y: root.pad
            width: root.cw - 4 * root.s
            spacing: 2 * root.s

            Repeater {
                model: root.svc ? root.svc.entries : []
                Rectangle {
                    id: entry
                    required property var modelData
                    required property int index
                    width: body.width
                    height: 27 * root.s
                    color: ma.containsMouse ? pal.amber : "transparent"
                    readonly property color ink: ma.containsMouse ? pal.sumi : pal.paper
                    Row {
                        id: lead
                        x: 4 * root.s
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8 * root.s
                        Text { text: entry.modelData.no; color: ma.containsMouse ? pal.sumi : pal.redInk
                               font.family: pal.cond; font.weight: Font.Bold; font.pixelSize: 19 * root.s
                               anchors.verticalCenter: parent.verticalCenter }
                        Text { text: entry.modelData.jp; color: entry.ink; font.family: pal.gothic; font.weight: Font.Black
                               font.pixelSize: 14 * root.s; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: entry.modelData.en; color: ma.containsMouse ? pal.sumi : pal.grey; font.family: pal.mono
                               font.pixelSize: 9.5 * root.s; font.letterSpacing: 1.2 * root.s; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Item {
                        anchors.left: lead.right; anchors.leftMargin: 6 * root.s
                        anchors.right: note.left; anchors.rightMargin: 6 * root.s
                        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 3 * root.s
                        height: 10 * root.s; clip: true
                        Text { text: "· · · · · · · · · · · · · · · · · · · · · · · ·"; color: ma.containsMouse ? pal.sumi : pal.greyLo
                               font.family: pal.mono; font.pixelSize: 9 * root.s }
                    }
                    Text { id: note; anchors.right: parent.right; anchors.rightMargin: 4 * root.s; anchors.verticalCenter: parent.verticalCenter
                           text: entry.modelData.note; color: ma.containsMouse ? pal.sumi : pal.greyLo
                           font.family: pal.mono; font.pixelSize: 9.5 * root.s }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: if (root.svc) root.svc.open(entry.index) }
                }
            }

            Item { width: 1; height: 8 * root.s }

            // ------------------------------------------------ this month
            Column {
                visible: root.svc ? root.svc.showCalendar : true
                width: body.width
                spacing: 3 * root.s
                Row {
                    spacing: 6 * root.s
                    Text { text: "今月"; color: pal.paper; font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 12 * root.s }
                    Text { text: "THIS MONTH · " + (root.svc ? root.svc.today.getFullYear() + "." + pal.pad(root.svc.today.getMonth() + 1) : "")
                           color: pal.amber; font.family: pal.mono; font.pixelSize: 9.5 * root.s; font.bold: true
                           anchors.verticalCenter: parent.verticalCenter }
                }
                Rectangle { width: body.width; height: 1; color: pal.greyLo }
                Grid {
                    id: cal
                    columns: 7
                    readonly property real cell: body.width / 7
                    Repeater {
                        model: ["日", "月", "火", "水", "木", "金", "土"]
                        Item {
                            required property string modelData
                            required property int index
                            width: cal.cell; height: 16 * root.s
                            Text { anchors.centerIn: parent; text: parent.modelData
                                   color: parent.index === 0 ? pal.redInk : parent.index === 6 ? pal.tealInk : pal.grey
                                   font.family: pal.gothic; font.pixelSize: 10 * root.s; font.bold: true }
                        }
                    }
                    Repeater {
                        model: root.svc ? [].concat.apply([], root.svc.weeks) : []
                        Item {
                            required property int modelData
                            required property int index
                            readonly property bool isToday: root.svc && modelData === root.svc.today.getDate()
                            width: cal.cell; height: 17 * root.s
                            Rectangle { anchors.centerIn: parent; width: cal.cell - 6 * root.s; height: parent.height - 2 * root.s
                                        color: pal.amber; visible: parent.isToday }
                            Text { anchors.centerIn: parent; visible: parent.modelData > 0; text: parent.modelData
                                   color: parent.isToday ? pal.sumi : parent.index % 7 === 0 ? pal.redInk : parent.index % 7 === 6 ? pal.tealInk : pal.paper
                                   font.family: pal.mono; font.pixelSize: 10.5 * root.s; font.weight: parent.isToday ? Font.Bold : Font.Normal }
                        }
                    }
                }
            }

            Item { width: 1; height: 8 * root.s }

            // ------------------------------------------------ colophon
            Column {
                width: body.width
                spacing: 2 * root.s
                Row {
                    spacing: 6 * root.s
                    Text { text: "奥付"; color: pal.paper; font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 12 * root.s }
                    Text { text: "COLOPHON"; color: pal.amber; font.family: pal.mono; font.pixelSize: 9.5 * root.s; font.bold: true
                           anchors.verticalCenter: parent.verticalCenter }
                }
                Rectangle { width: body.width; height: 1; color: pal.greyLo }
                Leader { width: body.width; s: root.s; size: 10; jp: "発行所"; en: "HOST"; value: root.svc ? root.svc.host : "" }
                Leader { width: body.width; s: root.s; size: 10; jp: "発行人"; en: "USER"; value: root.svc ? root.svc.user : "" }
                Leader { width: body.width; s: root.s; size: 10; jp: "印刷"; en: "KERNEL"; value: root.svc ? root.svc.kernel : "" }
                Leader { width: body.width; s: root.s; size: 10; jp: "版"; en: "EDITION"; value: root.svc ? root.svc.os : "" }
            }
        }
    }
}
