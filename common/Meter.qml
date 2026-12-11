import QtQuick

// A segmented meter, like an old hi-fi level display: filled blocks for the
// value, hollow outlines for the rest. Past `warnAt` the blocks turn amber,
// past `hotAt` red.
//   Meter { value: 0.42; segments: 32; width: 300 }
Item {
    id: m

    property real s: 1
    property real value: 0              // 0..1 (values > 1 clip)
    property int segments: 32
    property real gap: 2
    property real warnAt: 0.75
    property real hotAt: 0.9
    property color on: pal.paper
    property color warn: pal.amber
    property color hot: pal.redInk
    property color off: pal.ash

    Pal { id: pal }

    implicitHeight: 8 * s
    height: implicitHeight
    readonly property real seg: (width - (segments - 1) * gap * s) / segments
    readonly property int lit: isFinite(value) ? Math.round(Math.max(0, Math.min(1, value)) * segments) : 0

    Row {
        spacing: m.gap * m.s
        Repeater {
            model: m.segments
            Rectangle {
                required property int index
                readonly property real at: (index + 1) / m.segments
                width: m.seg; height: m.height
                color: index < m.lit ? (at > m.hotAt ? m.hot : at > m.warnAt ? m.warn : m.on) : "transparent"
                border.width: index < m.lit ? 0 : 1
                border.color: m.off
            }
        }
    }
}
