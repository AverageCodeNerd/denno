pragma ComponentBehavior: Bound

import QtQuick

// The masthead: the magazine's nameplate, set straight onto the wallpaper.
// A double rule and the issue line (VOL = the year, No. = the day of the
// year), a huge condensed clock printed twice, the red plate slightly out of
// register, the weekday as a ghosted kanji behind it, the date, and a strip of
// calendar facts with a barcode of today's date.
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
    readonly property date now: svc ? svc.now : new Date()

    Pal { id: pal }
    visible: pal.shows(root.screen)

    implicitWidth: 600 * s
    implicitHeight: col.implicitHeight

    readonly property string hhmm: {
        let h = now.getHours();
        if (svc && !svc.clock24) h = h % 12 || 12;
        return pal.pad(h) + ":" + pal.pad(now.getMinutes());
    }

    // the weekday, ghosted behind everything
    Text {
        x: 318 * root.s; y: -26 * root.s
        text: root.svc ? root.svc.day[0] : ""
        color: pal.paper
        opacity: 0.075
        font.family: pal.gothic
        font.weight: Font.Black
        font.pixelSize: 300 * root.s
    }

    Column {
        id: col
        width: root.implicitWidth
        spacing: 0

        // nameplate strip
        Item {
            width: parent.width
            height: 22 * root.s
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * root.s
                Rectangle {
                    width: plate.implicitWidth + 12 * root.s; height: 20 * root.s
                    color: pal.red
                    Text { id: plate; anchors.centerIn: parent; text: "電脳"; color: pal.paperHi
                           font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 13 * root.s }
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "DENNŌ · PERSONAL WORKSTATION"
                       color: pal.paper; font.family: pal.mono; font.pixelSize: 10.5 * root.s
                       font.letterSpacing: 1.6 * root.s; font.bold: true }
            }
            Text {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                text: root.svc ? "VOL." + String(root.svc.year).slice(2) + "  No." + pal.pad(root.svc.dayOfYear, 3) : ""
                color: pal.amber; font.family: pal.mono; font.pixelSize: 10.5 * root.s; font.letterSpacing: 1.2 * root.s
            }
        }
        Item { width: 1; height: 4 * root.s }
        Rectangle { width: parent.width; height: 3 * root.s; color: pal.paper }
        Item { width: 1; height: 2 * root.s }
        Rectangle { width: parent.width; height: 1; color: pal.paper; opacity: 0.8 }

        // the clock, printed twice: red plate under, paper plate over, off register
        Item {
            width: parent.width
            height: 158 * root.s
            Text {
                id: redPlate
                x: 4 * root.s; y: -30 * root.s + 3 * root.s
                text: root.hhmm
                color: pal.red
                opacity: 0.9
                font.family: pal.cond; font.weight: Font.Bold; font.pixelSize: 172 * root.s
                font.letterSpacing: -4 * root.s
            }
            Text {
                id: big
                x: 0; y: -30 * root.s
                text: root.hhmm
                color: pal.paper
                font.family: pal.cond; font.weight: Font.Bold; font.pixelSize: 172 * root.s
                font.letterSpacing: -4 * root.s
            }
            Column {
                x: big.x + big.contentWidth + 14 * root.s
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 26 * root.s
                spacing: 2 * root.s
                Text { visible: root.svc ? root.svc.showSeconds : true
                       text: pal.pad(root.now.getSeconds()); color: pal.amber
                       font.family: pal.mono; font.pixelSize: 30 * root.s; font.weight: Font.Medium }
                Text { text: root.svc && !root.svc.clock24 ? (root.now.getHours() < 12 ? "午前 AM" : "午後 PM") : (root.svc ? root.svc.tz : "")
                       color: pal.grey; font.family: pal.mono; font.pixelSize: 9.5 * root.s; font.letterSpacing: 1 * root.s }
            }
        }

        // the date
        Row {
            spacing: 10 * root.s
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.now.getFullYear() + "." + pal.pad(root.now.getMonth() + 1) + "." + pal.pad(root.now.getDate())
                color: pal.paper; font.family: pal.mono; font.pixelSize: 26 * root.s; font.weight: Font.Medium
                font.letterSpacing: 1 * root.s
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: dayJ.implicitWidth + 14 * root.s; height: 26 * root.s
                color: pal.paper
                Text { id: dayJ; anchors.centerIn: parent; text: root.svc ? root.svc.day[1] : ""; color: pal.sumi
                       font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 15 * root.s }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.svc ? root.svc.day[2] : ""
                color: pal.grey; font.family: pal.mono; font.pixelSize: 11 * root.s; font.letterSpacing: 3 * root.s
            }
        }

        Item { width: 1; height: 12 * root.s }

        // calendar facts, as a ruled table strip, with the barcode at the end
        Item {
            width: parent.width
            height: cells.height
            Row {
                id: cells
                component Cell: Item {
                    id: c
                    property string jp
                    property string en
                    property color tone: pal.paper
                    width: Math.max(cj.implicitWidth, ce.implicitWidth) + 22 * root.s
                    height: 42 * root.s
                    Rectangle { anchors.left: parent.left; width: 1; height: parent.height; color: pal.greyLo }
                    Column {
                        x: 9 * root.s; anchors.verticalCenter: parent.verticalCenter
                        spacing: 2 * root.s
                        Text { id: cj; text: c.jp; color: c.tone; font.family: pal.gothic; font.pixelSize: 14 * root.s; font.weight: Font.Bold }
                        Text { id: ce; text: c.en; color: pal.grey; font.family: pal.mono; font.pixelSize: 9 * root.s; font.letterSpacing: 1 * root.s }
                    }
                }
                Cell { jp: root.svc ? root.svc.month[0] : ""; en: root.svc ? root.svc.month[1] : ""; tone: pal.amberInk }
                Cell { jp: root.svc ? "第" + root.svc.isoWeek + "週" : ""; en: root.svc ? "WEEK " + pal.pad(root.svc.isoWeek) : "" }
                Cell { jp: root.svc ? root.svc.dayOfYear + "日目" : ""; en: root.svc ? "DAY " + root.svc.dayOfYear + " / " + root.svc.daysInYear : "" }
                Cell { jp: root.svc ? "残" + (root.svc.daysInYear - root.svc.dayOfYear) + "日" : ""; en: "LEFT THIS YEAR"; tone: pal.redInk }
                Rectangle { width: 1; height: 42 * root.s; color: pal.greyLo }
            }
            Barcode {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                s: root.s
                ink: pal.paper
                code: root.now.getFullYear() + pal.pad(root.now.getMonth() + 1) + pal.pad(root.now.getDate())
            }
        }
    }
}
