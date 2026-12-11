import QtQuick

// A dot-matrix history graph, like a modem log printed on a dot-matrix
// printer: one column of dots per sample, newest on the right. Repaints only
// when `samples` changes (once per poll), never per frame.
//   DotGraph { samples: [..]; max: 1e6; color: pal.tealInk; width: 300; height: 36 }
Canvas {
    id: g

    property var samples: []
    property var samples2: []           // optional second series, drawn hollow
    property real max: 1
    property real s: 1
    property color color: "#7FCAD2"
    property color color2: "#E07A6C"
    property color grid: "#3D3833"
    property real pitch: 4

    onSamplesChanged: requestPaint()
    onSamples2Changed: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const p = pitch * s, r = 1.1 * s;
        const cols = Math.floor(width / p), rows = Math.floor(height / p);
        const top = Math.max(max, 1);
        ctx.fillStyle = grid;
        for (let y = 0; y < rows; y++) ctx.fillRect(0, y * p + p / 2, width, 0.5);
        function draw(series, col, filled) {
            const n = series.length;
            for (let i = 0; i < Math.min(n, cols); i++) {
                const v = series[n - 1 - i];
                const h = Math.max(isFinite(v) && v > 0 ? 1 : 0, Math.round(Math.min(1, v / top) * rows));
                const x = width - (i + 0.5) * p;
                for (let k = 0; k < h; k++) {
                    const y = height - (k + 0.5) * p;
                    ctx.beginPath();
                    ctx.arc(x, y, r, 0, Math.PI * 2);
                    if (filled) { ctx.fillStyle = col; ctx.fill(); }
                    else { ctx.strokeStyle = col; ctx.lineWidth = 0.8 * s; ctx.stroke(); }
                }
            }
        }
        draw(samples2 || [], color2, false);
        draw(samples || [], color, true);
    }
}
