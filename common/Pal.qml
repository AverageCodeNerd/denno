import QtQuick

// Dennō's palette and type, shared by every widget (copied into each plugin by
// build.py; the source of truth is design/tokens.json, which build.py writes in).
QtObject {
    id: pal

    // ink
    readonly property color sumi: "@sumi@"
    readonly property color coal: "@coal@"
    readonly property color dirt: "@dirt@"
    readonly property color dirtHi: "@dirtHi@"
    readonly property color ash: "@ash@"
    readonly property color grey: "@grey@"
    readonly property color greyLo: "@greyLo@"
    readonly property color paper: "@paper@"
    readonly property color paperHi: "@paperHi@"
    // accents
    readonly property color amber: "@amber@"
    readonly property color amberInk: "@amberInk@"
    readonly property color amberDeep: "@amberDeep@"
    readonly property color red: "@red@"
    readonly property color redInk: "@redInk@"
    readonly property color redDeep: "@redDeep@"
    readonly property color teal: "@teal@"
    readonly property color tealInk: "@tealInk@"
    readonly property color tealDeep: "@tealDeep@"
    readonly property color forest: "@forest@"

    // the monitor the widgets belong on (the one at the origin, from build.py).
    // Ryoku's desktop draws every widget on every monitor; each Dennō widget
    // hides itself, and stops its work, everywhere else. Empty = show anywhere.
    readonly property string primaryScreen: "@primaryScreen@"
    function shows(scr) { return !scr || primaryScreen === "" || scr.name === primaryScreen; }

    function family(list) {
        const all = Qt.fontFamilies();
        for (let i = 0; i < list.length; i++)
            if (all.indexOf(list[i]) >= 0) return list[i];
        return list[list.length - 1];
    }
    readonly property string gothic: family(["Noto Sans CJK JP", "Noto Sans JP"])
    readonly property string mincho: family(["Noto Serif CJK JP", "Noto Serif JP", gothic])
    readonly property string sans: family(["IBM Plex Sans", "Inter", gothic])
    readonly property string cond: family(["IBM Plex Sans Condensed", "IBM Plex Sans", "Inter"])
    readonly property string mono: family(["IBM Plex Mono", "JetBrainsMono Nerd Font", "monospace"])

    // 2-digit and fixed-width helpers for readouts
    function pad(n, w) { let s = String(Math.floor(n)); while (s.length < (w || 2)) s = "0" + s; return s; }
    function pct(v) { return isFinite(v) ? Math.round(v * 100) + "%" : "—"; }
    function gib(kib) { return isFinite(kib) ? (kib / 1048576).toFixed(1) : "—"; }
    function rate(bps) {
        if (!isFinite(bps)) return "—";
        if (bps >= 1048576) return (bps / 1048576).toFixed(1) + " MB/s";
        if (bps >= 1024) return (bps / 1024).toFixed(0) + " kB/s";
        return Math.round(bps) + " B/s";
    }
}
