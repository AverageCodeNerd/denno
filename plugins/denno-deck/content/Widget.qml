pragma ComponentBehavior: Bound

import QtQuick

// The deck: 再生 NOW PLAYING as a cassette J-card printed on aged paper, with a
// tape window whose reels step round while playing, a mechanical counter and
// transport keys; under it, pasted slightly askew, 音量 MIXER: the output
// volume as a segmented VU meter (click, drag or scroll it) and a mute key.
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
    readonly property bool hasMedia: svc && svc.player !== null

    Pal { id: pal }
    visible: pal.shows(root.screen)
    // the copy on another monitor is hidden; tell its service to stay idle
    Binding { target: root.svc; property: "shown"; value: root.visible; when: root.svc !== null }

    readonly property real pad: 14 * s
    implicitWidth: 420 * s
    implicitHeight: card.height + mixer.height - 6 * s

    // ---------------------------------------------------------------- J-card
    Sheet {
        id: card
        width: root.implicitWidth
        height: tabH + cardBody.implicitHeight + 2 * root.pad
        s: root.s
        tone: "paper"
        tab: "再生"
        tabEn: "NOW PLAYING"
        tabNo: "03"
        shadowColor: pal.sumi
        tape: true
        rotation: -0.8          // pasted by hand, a little askew
        antialiasing: true

        Column {
            id: cardBody
            x: root.pad; y: root.pad
            width: card.width - 2 * root.pad
            spacing: 10 * root.s

            Row {
                width: parent.width
                spacing: 14 * root.s

                // the tape window: two reels, the tape between them
                Rectangle {
                    id: shell
                    width: 150 * root.s; height: 78 * root.s
                    color: pal.sumi
                    Rectangle { anchors.fill: parent; anchors.margins: 4 * root.s; color: "transparent"; border.width: 1; border.color: pal.greyLo }
                    Text { x: 8 * root.s; y: 6 * root.s; text: "A"; color: pal.amber; font.family: pal.mono; font.pixelSize: 10 * root.s; font.bold: true }
                    Text { anchors.right: parent.right; anchors.rightMargin: 8 * root.s; y: 6 * root.s
                           text: "C-60"; color: pal.grey; font.family: pal.mono; font.pixelSize: 9 * root.s }
                    // tape between the reels, wound by how far through the track we are
                    readonly property real done: root.svc && isFinite(root.svc.length) && root.svc.length > 0
                                                 ? Math.min(1, root.svc.position / root.svc.length) : 0.35
                    Rectangle { x: reelL.x + reelL.width / 2; y: reelL.y + reelL.height - 6 * root.s
                                width: reelR.x - reelL.x; height: 2 * root.s; color: "#3a2a1c" }
                    component Reel: Item {
                        id: reel
                        property real wound: 0.5
                        width: 40 * root.s; height: width
                        Rectangle { anchors.centerIn: parent; width: parent.width * (0.55 + 0.45 * reel.wound); height: width
                                    radius: width / 2; color: "#3a2a1c" }
                        Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: width; radius: width / 2
                                    color: pal.paper }
                        Item {
                            anchors.centerIn: parent
                            width: parent.width * 0.5; height: width
                            rotation: (root.svc ? root.svc.reelStep : 0) * 30
                            Repeater {
                                model: 6
                                Rectangle { required property int index
                                            anchors.centerIn: parent; width: 2 * root.s; height: parent.height * 0.82
                                            rotation: index * 30; color: pal.sumi; antialiasing: true }
                            }
                            Rectangle { anchors.centerIn: parent; width: parent.width * 0.36; height: width; radius: width / 2; color: pal.sumi }
                        }
                    }
                    Reel { id: reelL; x: 18 * root.s; y: 22 * root.s; wound: 1 - shell.done }
                    Reel { id: reelR; x: shell.width - 18 * root.s - width; y: 22 * root.s; wound: shell.done }
                }

                // title block
                Column {
                    width: parent.width - shell.width - 14 * root.s
                    spacing: 3 * root.s
                    Text {
                        width: parent.width
                        text: root.hasMedia && root.svc.title ? root.svc.title : "NO TAPE"
                        color: pal.sumi
                        font.family: pal.gothic; font.weight: Font.Black; font.pixelSize: 17 * root.s
                        wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                        lineHeight: 0.95
                    }
                    Text {
                        width: parent.width
                        text: root.hasMedia ? (root.svc.artist || "—") : "再生中のメディアはありません"
                        color: pal.red
                        font.family: root.hasMedia ? pal.mono : pal.gothic; font.pixelSize: 11 * root.s; font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: root.hasMedia ? root.svc.album : "nothing is playing"
                        color: "#5b5349"
                        font.family: pal.mincho; font.pixelSize: 11 * root.s
                        elide: Text.ElideRight
                    }
                }
            }

            // 周波数分析 SPECTRUM: a hi-fi VFD window. 24 bands of 12 segments,
            // teal phosphor, amber above -6, red at the top, with peak-hold caps
            Rectangle {
                id: vfd
                visible: root.svc ? root.svc.showSpectrum : true
                width: parent.width
                height: 66 * root.s
                color: pal.sumi
                readonly property bool live: root.svc ? root.svc.bands.length > 0 : false
                Rectangle { anchors.fill: parent; anchors.margins: 3 * root.s; color: "transparent"; border.width: 1; border.color: pal.greyLo }
                Text { x: 8 * root.s; y: 6 * root.s; text: "周波数分析"; color: pal.grey
                       font.family: pal.gothic; font.pixelSize: 9 * root.s; font.bold: true }
                Text { x: 8 * root.s; y: 18 * root.s; text: "SPECTRUM"; color: pal.greyLo
                       font.family: pal.mono; font.pixelSize: 7.5 * root.s; font.letterSpacing: 1 * root.s }
                Text { x: 8 * root.s; anchors.bottom: parent.bottom; anchors.bottomMargin: 6 * root.s
                       text: vfd.live ? "● LIVE" : "無信号 NO SIGNAL"; color: vfd.live ? pal.redInk : pal.greyLo
                       font.family: vfd.live ? pal.mono : pal.gothic; font.pixelSize: 7.5 * root.s }
                Canvas {
                    id: grid
                    x: bars.x; y: bars.y; width: bars.width; height: bars.height
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const n = root.svc ? root.svc.bandCount : 24, rows = 12;
                        const gap = Math.max(1, Math.round(2 * root.s));
                        const bw = (width - (n - 1) * gap) / n, sh = (height - (rows - 1) * gap) / rows;
                        ctx.fillStyle = pal.tealDeep;
                        for (let i = 0; i < n; i++)
                            for (let r = 0; r < rows; r++)
                                ctx.fillRect(i * (bw + gap), height - (r + 1) * sh - r * gap, bw, sh);
                    }
                }
                Canvas {
                    id: bars
                    x: 76 * root.s; y: 7 * root.s
                    width: parent.width - x - 8 * root.s
                    height: parent.height - 22 * root.s
                    readonly property var b: root.svc ? root.svc.bands : []
                    readonly property var pk: root.svc ? root.svc.peaks : []
                    renderTarget: Canvas.FramebufferObject
                    renderStrategy: Canvas.Cooperative
                    onBChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const n = root.svc ? root.svc.bandCount : 24, rows = 12;
                        const gap = Math.max(1, Math.round(2 * root.s));
                        const bw = (width - (n - 1) * gap) / n;
                        const sh = (height - (rows - 1) * gap) / rows;
                        for (let i = 0; i < n; i++) {
                            const lit = Math.round((b[i] || 0) * rows);
                            const top = Math.round((pk[i] || 0) * rows);
                            const x = i * (bw + gap);
                            for (let r = 0; r < rows; r++) {
                                let c;
                                if (r < lit) c = r >= 10 ? pal.redInk : r >= 8 ? pal.amber : pal.tealInk;
                                else if (r === top - 1 && top > lit) c = pal.paperHi;
                                else continue;      // unlit: the grid underneath shows
                                ctx.fillStyle = c;
                                ctx.fillRect(x, height - (r + 1) * sh - r * gap, bw, sh);
                            }
                        }
                    }
                }
                // frequency scale under the bands
                Item {
                    x: bars.x; width: bars.width
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 4 * root.s
                    height: 10 * root.s
                    Repeater {
                        model: ["63", "250", "1k", "4k", "16k"]
                        Text { required property string modelData; required property int index
                               x: index * (parent.width - implicitWidth) / 4
                               text: modelData; color: pal.grey; font.family: pal.mono; font.pixelSize: 7.5 * root.s }
                    }
                }
                // scanlines over the glass
                Image { anchors.fill: parent; source: Qt.resolvedUrl("../assets/scan.png"); fillMode: Image.Tile; opacity: 0.35; smooth: false }
            }

            // counter and progress
            Row {
                width: parent.width
                spacing: 10 * root.s
                Row {
                    id: counter
                    spacing: 2 * root.s
                    readonly property string digits: root.svc ? root.svc.clock(root.svc.position).replace(":", "") : "----"
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            width: 15 * root.s; height: 20 * root.s
                            color: pal.sumi
                            Text { anchors.centerIn: parent; text: counter.digits[index] || "-"; color: pal.paperHi
                                   font.family: pal.mono; font.pixelSize: 13 * root.s; font.weight: Font.Medium }
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: pal.coal; opacity: 0.8 }
                        }
                    }
                }
                Column {
                    width: parent.width - counter.width - 10 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3 * root.s
                    Item {
                        width: parent.width; height: 8 * root.s
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: pal.sumi }
                        Repeater {
                            model: 11
                            Rectangle { required property int index; x: index * (parent.width - 1) / 10; width: 1
                                        height: index % 5 === 0 ? 8 * root.s : 4 * root.s; anchors.verticalCenter: parent.verticalCenter
                                        color: pal.sumi }
                        }
                        Rectangle {
                            x: shell.done * (parent.width - width); anchors.verticalCenter: parent.verticalCenter
                            width: 4 * root.s; height: 10 * root.s; color: pal.red
                        }
                    }
                    Text {
                        text: root.svc ? root.svc.clock(root.svc.position) + " / " + root.svc.clock(root.svc.length)
                                         + (root.svc.source ? "   ·   SRC " + root.svc.source.toUpperCase() : "") : ""
                        color: "#5b5349"; font.family: pal.mono; font.pixelSize: 9 * root.s
                        width: parent.width; elide: Text.ElideRight
                    }
                }
            }

            // transport keys, like the piano keys on a tape deck
            Row {
                spacing: 4 * root.s
                component Key: Rectangle {
                    id: k
                    property string glyph
                    property string label
                    property bool lit: false
                    signal pressed()
                    width: 76 * root.s; height: 26 * root.s
                    color: lit ? pal.red : (ma.pressed ? pal.dirt : pal.sumi)
                    y: ma.pressed ? 2 * root.s : 0
                    Rectangle { anchors.top: parent.bottom; width: parent.width; height: ma.pressed ? 0 : 2 * root.s; color: "#00000088" }
                    Row {
                        anchors.centerIn: parent
                        spacing: 6 * root.s
                        Text { text: k.glyph; color: pal.paperHi; font.family: pal.mono; font.pixelSize: 11 * root.s; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: k.label; color: pal.paper; font.family: pal.mono; font.pixelSize: 9 * root.s; font.letterSpacing: 1 * root.s; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { id: ma; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: k.pressed() }
                }
                Key { glyph: "◀◀"; label: "REW"; onPressed: if (root.svc) root.svc.prev() }
                Key { glyph: root.svc && root.svc.playing ? "❚❚" : "▶"; label: root.svc && root.svc.playing ? "PAUSE" : "PLAY"
                      lit: root.svc ? root.svc.playing : false; onPressed: if (root.svc) root.svc.toggle() }
                Key { glyph: "▶▶"; label: "FF"; onPressed: if (root.svc) root.svc.next() }
            }
        }
    }

    // ---------------------------------------------------------------- mixer
    Sheet {
        id: mixer
        x: -22 * root.s
        y: card.height - 6 * root.s
        width: root.implicitWidth - 40 * root.s
        height: tabH + mixBody.implicitHeight + 2 * 12 * root.s
        s: root.s
        tab: "音量"
        tabEn: "MIXER"
        tabNo: "04"
        shadowColor: pal.red
        shadowX: 4; shadowY: 4

        Column {
            id: mixBody
            x: 12 * root.s; y: 12 * root.s
            width: mixer.width - 24 * root.s
            spacing: 6 * root.s

            Row {
                width: parent.width
                spacing: 8 * root.s
                Text { text: "出力"; color: pal.grey; font.family: pal.gothic; font.pixelSize: 11 * root.s; anchors.verticalCenter: parent.verticalCenter }
                Text { text: "OUT"; color: pal.grey; font.family: pal.mono; font.pixelSize: 9.5 * root.s; anchors.verticalCenter: parent.verticalCenter }
                Text { width: parent.width - 150 * root.s; elide: Text.ElideRight
                       text: root.svc ? root.svc.sinkName : ""; color: pal.paper; font.family: pal.mono; font.pixelSize: 9.5 * root.s
                       anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                width: parent.width
                spacing: 10 * root.s
                Text {
                    id: volTxt
                    width: 62 * root.s
                    text: root.svc && isFinite(root.svc.volume) ? Math.round(root.svc.volume * 100) : "—"
                    color: root.svc && root.svc.muted ? pal.greyLo : pal.paper
                    font.family: pal.cond; font.weight: Font.Bold; font.pixelSize: 34 * root.s
                    font.strikeout: root.svc ? root.svc.muted : false
                }
                Column {
                    width: parent.width - volTxt.width - mute.width - 20 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3 * root.s
                    Item {
                        id: vu
                        width: parent.width; height: 14 * root.s
                        readonly property real peak: root.svc ? root.svc.maxVolume : 1
                        Meter {
                            anchors.fill: parent
                            s: root.s
                            segments: 30
                            value: root.svc && isFinite(root.svc.volume) ? root.svc.volume / vu.peak : 0
                            warnAt: 0.70 / vu.peak * (vu.peak > 1 ? 1.15 : 1)
                            hotAt: vu.peak > 1 ? 1 / vu.peak : 0.92
                            on: root.svc && root.svc.muted ? pal.greyLo : pal.forest
                            warn: root.svc && root.svc.muted ? pal.greyLo : pal.amber
                            hot: root.svc && root.svc.muted ? pal.greyLo : pal.redInk
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function set(x) { if (root.svc) root.svc.setVolume(Math.max(0, Math.min(1, x / width)) * vu.peak); }
                            onPressed: m => set(m.x)
                            onPositionChanged: m => { if (pressed) set(m.x); }
                            onWheel: w => { if (root.svc && isFinite(root.svc.volume)) root.svc.setVolume(root.svc.volume + (w.angleDelta.y > 0 ? 0.02 : -0.02)); }
                        }
                    }
                    Item {
                        width: parent.width; height: 10 * root.s
                        Repeater {
                            model: 5
                            Text { required property int index
                                   x: index * (parent.width - implicitWidth) / 4
                                   text: Math.round(index * 25 * vu.peak); color: pal.greyLo; font.family: pal.mono; font.pixelSize: 8 * root.s }
                        }
                    }
                }
                Rectangle {
                    id: mute
                    width: 58 * root.s; height: 30 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property bool on: root.svc ? root.svc.muted : false
                    color: on ? pal.red : "transparent"
                    border.width: 1; border.color: on ? pal.red : pal.grey
                    Column {
                        anchors.centerIn: parent
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "消音"; color: mute.on ? pal.paperHi : pal.paper
                               font.family: pal.gothic; font.weight: Font.Bold; font.pixelSize: 11 * root.s }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "MUTE"; color: mute.on ? pal.paperHi : pal.grey
                               font.family: pal.mono; font.pixelSize: 8 * root.s; font.letterSpacing: 1 * root.s }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.svc) root.svc.toggleMute() }
                }
            }
        }
    }
}
