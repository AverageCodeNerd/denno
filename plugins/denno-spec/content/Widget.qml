pragma ComponentBehavior: Bound

import QtQuick

// 仕様書 SPEC SHEET: the machine as a magazine's hardware spec page. Numbered
// sections, a big figure per section, segmented meters, per-core bars, dot
// leaders and a dot-matrix network log. Every number is live.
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
    function v(name, fallback) { return svc && svc[name] !== undefined ? svc[name] : fallback; }

    Pal { id: pal }
    visible: pal.shows(root.screen)
    // the copy on another monitor is hidden; tell its service to stay idle
    Binding { target: root.svc; property: "shown"; value: root.visible; when: root.svc !== null }

    readonly property real pad: 14 * s
    readonly property real cw: implicitWidth - 2 * pad
    implicitWidth: 430 * s
    implicitHeight: sheet.tabH + body.implicitHeight + 2 * pad

    function temp(c) { return isFinite(c) ? Math.round(c) + "°C" : "—"; }

    // a section header: red number, Japanese, English, and a note at the right
    component Head: Item {
        id: h
        property string no
        property string jp
        property string en
        property string note
        width: root.cw
        height: 20 * root.s
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * root.s
            Rectangle { width: 20 * root.s; height: 14 * root.s; color: pal.red; anchors.verticalCenter: parent.verticalCenter
                Text { anchors.centerIn: parent; text: h.no; color: pal.paperHi; font.family: pal.mono; font.pixelSize: 9.5 * root.s; font.bold: true } }
            Text { text: h.jp; color: pal.paper; font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 13 * root.s
                   anchors.verticalCenter: parent.verticalCenter }
            Text { text: h.en; color: pal.amber; font.family: pal.mono; font.pixelSize: 10 * root.s; font.bold: true
                   font.letterSpacing: 1.4 * root.s; anchors.verticalCenter: parent.verticalCenter }
        }
        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
               width: Math.min(implicitWidth, root.cw * 0.52); elide: Text.ElideRight; horizontalAlignment: Text.AlignRight
               text: h.note; color: pal.grey; font.family: pal.mono; font.pixelSize: 9 * root.s }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: pal.greyLo }
    }
    // a big figure with its unit, used once per section
    component Figure: Row {
        id: f
        property string value
        property string unit: "%"
        property color tone: pal.paper
        spacing: 2 * root.s
        Text { text: f.value; color: f.tone; font.family: pal.cond; font.weight: Font.Bold; font.pixelSize: 40 * root.s
               font.letterSpacing: -1 * root.s }
        Text { text: f.unit; color: pal.grey; font.family: pal.mono; font.pixelSize: 11 * root.s
               anchors.baseline: parent.children[0].baseline }
    }

    Sheet {
        id: sheet
        anchors.fill: parent
        s: root.s
        tab: "仕様書"
        tabEn: "SPEC SHEET"
        tabNo: "02"
        marks: true

        // 実測: "measured" - a rubber stamp saying these are live readings
        Item {
            parent: sheet
            z: 10
            x: sheet.width - 104 * root.s; y: sheet.height - 34 * root.s
            width: 96 * root.s; height: 44 * root.s
            rotation: -6
            opacity: 0.86
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 2 * root.s; border.color: pal.redInk }
            Rectangle { anchors.fill: parent; anchors.margins: 4 * root.s; color: "transparent"; border.width: 1; border.color: pal.redInk }
            Row {
                anchors.centerIn: parent
                spacing: 6 * root.s
                Text { text: "実測"; color: pal.redInk; font.family: pal.mincho; font.weight: Font.Black; font.pixelSize: 18 * root.s
                       anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text { text: "LIVE"; color: pal.redInk; font.family: pal.mono; font.pixelSize: 9 * root.s; font.bold: true }
                    Text { text: "DATA"; color: pal.redInk; font.family: pal.mono; font.pixelSize: 9 * root.s; font.bold: true }
                }
            }
            Image { anchors.fill: parent; source: Qt.resolvedUrl("../assets/grain.png"); fillMode: Image.Tile; opacity: 0.35; smooth: false }
        }

        Column {
            id: body
            x: root.pad; y: root.pad
            width: root.cw
            spacing: 7 * root.s

            // ------------------------------------------------ 01 CPU
            Head { no: "01"; jp: "処理装置"; en: "CPU"; note: root.v("cpuModel", "") }
            Row {
                spacing: 12 * root.s
                Figure { width: 92 * root.s; value: isFinite(root.v("cpu", NaN)) ? Math.round(root.svc.cpu * 100) : "—" }
                Column {
                    width: root.cw - 104 * root.s
                    spacing: 5 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    Meter { width: parent.width; s: root.s; value: root.v("cpu", 0); segments: 36 }
                    // per-core load as thin vertical bars
                    Item {
                        visible: root.v("showCores", true)
                        width: parent.width; height: 20 * root.s
                        Row {
                            id: coreRow
                            readonly property var cs: root.v("cores", [])
                            readonly property real bw: cs.length ? (parent.width - (cs.length - 1) * 2 * root.s) / cs.length : 0
                            spacing: 2 * root.s
                            Repeater {
                                model: coreRow.cs.length
                                Item {
                                    required property int index
                                    width: coreRow.bw; height: 20 * root.s
                                    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: pal.ash }
                                    Rectangle {
                                        anchors.bottom: parent.bottom; width: parent.width
                                        readonly property real u: coreRow.cs[index] || 0
                                        height: Math.max(1, parent.height * u)
                                        color: u > 0.9 ? pal.redInk : u > 0.6 ? pal.amber : pal.paper
                                        opacity: 0.9
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Row {
                width: root.cw
                spacing: 14 * root.s
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "周波数"; en: "FREQ"
                         value: isFinite(root.v("ghz", NaN)) ? root.svc.ghz.toFixed(2) + " GHz" : "—" }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "温度"; en: "TEMP"
                         value: root.temp(root.v("cpuTemp", NaN))
                         valueColor: root.v("cpuTemp", 0) > 85 ? pal.redInk : pal.amberInk }
            }

            Item { width: 1; height: 2 * root.s }

            // ------------------------------------------------ 02 GPU
            Head { no: "02"; jp: "画像処理"; en: "GPU"; note: root.v("gpuName", "") + (root.v("gpuDev", "") ? "" : "  (NOT FOUND)") }
            Row {
                spacing: 12 * root.s
                Figure { width: 92 * root.s; value: isFinite(root.v("gpu", NaN)) ? Math.round(root.svc.gpu * 100) : "—" }
                Column {
                    width: root.cw - 104 * root.s
                    spacing: 5 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    Meter { width: parent.width; s: root.s; value: root.v("gpu", 0); segments: 36 }
                    Row {
                        width: parent.width
                        spacing: 8 * root.s
                        Text { id: vl; text: "VRAM"; color: pal.grey; font.family: pal.mono; font.pixelSize: 9.5 * root.s
                               anchors.verticalCenter: parent.verticalCenter }
                        Meter { width: parent.width - vl.width - vv.width - 16 * root.s; s: root.s; height: 5 * root.s
                                anchors.verticalCenter: parent.verticalCenter
                                value: root.svc ? root.svc.vramUsed / root.svc.vramTotal : 0; segments: 24; on: pal.tealInk
                                warnAt: 0.85; hotAt: 0.95 }
                        Text { id: vv; color: pal.tealInk; font.family: pal.mono; font.pixelSize: 9.5 * root.s
                               anchors.verticalCenter: parent.verticalCenter
                               text: root.svc && isFinite(root.svc.vramUsed) ? (root.svc.vramUsed / 1073741824).toFixed(1) + "/" + (root.svc.vramTotal / 1073741824).toFixed(0) + "G" : "—" }
                    }
                }
            }
            Grid {
                columns: 2
                columnSpacing: 14 * root.s
                rowSpacing: 4 * root.s
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "温度"; en: "EDGE"; value: root.temp(root.v("gpuEdge", NaN)) }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "接合"; en: "JUNCT"; value: root.temp(root.v("gpuJunction", NaN))
                         valueColor: root.v("gpuJunction", 0) > 95 ? pal.redInk : pal.amberInk }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "電力"; en: "POWER"
                         value: isFinite(root.v("gpuPower", NaN)) ? Math.round(root.svc.gpuPower) + " W" : "—" }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "送風"; en: "FAN"
                         value: isFinite(root.v("gpuFan", NaN)) ? Math.round(root.svc.gpuFan) + " rpm" : "—" }
            }

            Item { width: 1; height: 2 * root.s }

            // ------------------------------------------------ 03 memory + disk
            Head { no: "03"; jp: "記憶装置"; en: "MEMORY / DISK"
                   note: root.svc && isFinite(root.svc.memTotal) ? pal.gib(root.svc.memTotal) + " GiB INSTALLED" : "" }
            // memory as one ruled bar: used (paper), cache (hatched), free (empty)
            Item {
                width: root.cw; height: 14 * root.s
                readonly property real t: root.v("memTotal", 1) || 1
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: pal.grey }
                Rectangle { x: 1; y: 1; height: parent.height - 2; color: pal.paper
                            width: Math.max(0, (parent.width - 2) * (root.v("memUsed", 0) / parent.t)) }
                Row {
                    x: 1 + (parent.width - 2) * (root.v("memUsed", 0) / parent.t); y: 1
                    width: Math.max(0, (parent.width - 2) * Math.min(root.v("memCache", 0), parent.t - root.v("memUsed", 0)) / parent.t)
                    height: parent.height - 2
                    clip: true
                    spacing: 3 * root.s
                    Repeater { model: 120; Rectangle { width: 1; height: parent.height; color: pal.grey } }
                }
            }
            Grid {
                columns: 2
                columnSpacing: 14 * root.s
                rowSpacing: 4 * root.s
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "使用"; en: "USED"
                         value: root.svc ? pal.gib(root.svc.memUsed) + " GiB" : "—" }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "緩衝"; en: "CACHE"
                         value: root.svc ? pal.gib(root.svc.memCache) + " GiB" : "—"; valueColor: pal.grey }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "交換"; en: "SWAP"
                         value: root.svc && root.svc.swapTotal > 0 ? pal.gib(root.svc.swapUsed) + "/" + pal.gib(root.svc.swapTotal) : "none" }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "根"; en: "DISK /"
                         visible: root.v("showDisk", true)
                         value: root.svc && isFinite(root.svc.diskUsed) ? Math.round(root.svc.diskUsed / 1e9) + "/" + Math.round(root.svc.diskSize / 1e9) + " GB" : "—"
                         valueColor: root.svc && root.svc.diskUsed / root.svc.diskSize > 0.9 ? pal.redInk : pal.amberInk }
            }

            Item { width: 1; height: 2 * root.s }

            // ------------------------------------------------ 04 network
            Head { no: "04"; jp: "通信"; en: "NETWORK"
                   note: root.v("iface", "") ? root.svc.iface + " · " + root.svc.ifaceState + (root.svc.vpn ? "  +" + root.svc.vpn : "") : "OFFLINE" }
            Item {
                width: root.cw; height: 44 * root.s
                DotGraph {
                    anchors.fill: parent
                    s: root.s
                    samples: root.v("rxHist", [])
                    samples2: root.v("txHist", [])
                    max: root.v("netPeak", 1)
                    color: pal.tealInk
                    color2: pal.redInk
                    grid: pal.ash
                }
            }
            Row {
                width: root.cw
                spacing: 14 * root.s
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "受信"; en: "RX ●"; valueColor: pal.tealInk
                         value: pal.rate(root.v("rx", NaN)) }
                Leader { width: (root.cw - 14 * root.s) / 2; s: root.s; jp: "送信"; en: "TX ○"; valueColor: pal.redInk
                         value: pal.rate(root.v("tx", NaN)) }
            }

            Item { width: 1; height: 2 * root.s }

            // ------------------------------------------------ 05 system, as a ruled table
            Head { no: "05"; jp: "稼働"; en: "SYSTEM"; note: root.v("host", "") }
            Row {
                width: root.cw
                component Cell: Item {
                    id: c
                    property string jp
                    property string en
                    property string value
                    width: root.cw / 3; height: 38 * root.s
                    Rectangle { width: 1; height: parent.height; color: pal.greyLo }
                    Column {
                        x: 8 * root.s; anchors.verticalCenter: parent.verticalCenter
                        spacing: 1 * root.s
                        Text { text: c.jp + "  " + c.en; color: pal.grey; font.family: pal.mono; font.pixelSize: 9 * root.s }
                        Text { text: c.value; color: pal.paper; font.family: pal.mono; font.pixelSize: 12.5 * root.s; font.weight: Font.Medium }
                    }
                }
                Cell { jp: "稼働"; en: "UP"; value: root.svc ? root.svc.since(root.svc.uptime) : "—" }
                Cell { jp: "負荷"; en: "LOAD"; value: root.v("load", "—") }
                Cell { jp: "工程"; en: "PROCS"; value: root.v("procs", "—") }
            }
            Text {
                width: root.cw
                elide: Text.ElideRight
                text: "LINUX " + root.v("kernel", "") + "  ·  READ FROM /proc + /sys EVERY " + root.v("interval", 2) + "s"
                color: pal.greyLo; font.family: pal.mono; font.pixelSize: 8.5 * root.s; font.letterSpacing: 0.8 * root.s
            }
        }
    }
}
