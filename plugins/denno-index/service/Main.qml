pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// The index's logic, no UI: the contents entries and what each one opens, the
// month for the calendar, and the machine's identity for the colophon.
// What runs: a program only when you click an entry (kitty, firefox, nautilus
// or ryoku-shell, started detached with a fixed argument list); a timer once a
// minute to roll the calendar over at midnight. /usr/lib/os-release and two
// /proc files are read once. Nothing is written; no network.
Item {
    id: svc

    property var pluginApi
    readonly property var settings: pluginApi ? pluginApi.pluginSettings : null
    function opt(key, fallback) {
        return settings && settings[key] !== undefined && settings[key] !== null ? settings[key] : fallback;
    }
    readonly property bool showCalendar: opt("showCalendar", true)

    // number, Japanese, English, what runs
    readonly property var entries: [
        { no: "01", jp: "端末", en: "TERMINAL", cmd: ["kitty"], note: "kitty" },
        { no: "02", jp: "閲覧", en: "BROWSER", cmd: ["firefox"], note: "firefox" },
        { no: "03", jp: "書類", en: "FILES", cmd: ["nautilus"], note: "nautilus" },
        { no: "04", jp: "検索", en: "SEARCH", cmd: ["ryoku-shell", "launcher"], note: "launcher" },
        { no: "05", jp: "設定", en: "SETTINGS", cmd: ["ryoku-shell", "settings"], note: "hub" },
        { no: "06", jp: "施錠", en: "LOCK", cmd: ["ryoku-shell", "lock"], note: "lock" }
    ]
    function open(i) {
        const e = entries[i];
        if (e) Quickshell.execDetached(e.cmd);
    }

    property date today: new Date()
    Timer { running: true; repeat: true; interval: 60000; onTriggered: { const n = new Date(); if (n.getDate() !== svc.today.getDate()) svc.today = n; } }

    // the month as weeks of 7 (Sunday first, as Japanese wall calendars are)
    readonly property var weeks: {
        const y = today.getFullYear(), m = today.getMonth();
        const first = new Date(y, m, 1).getDay();
        const days = new Date(y, m + 1, 0).getDate();
        const cells = [];
        for (let i = 0; i < first; i++) cells.push(0);
        for (let d = 1; d <= days; d++) cells.push(d);
        while (cells.length % 7) cells.push(0);
        const out = [];
        for (let i = 0; i < cells.length; i += 7) out.push(cells.slice(i, i + 7));
        return out;
    }

    FileView { id: osF; path: "/usr/lib/os-release"; blockLoading: true }
    FileView { id: hostF; path: "/proc/sys/kernel/hostname"; blockLoading: true }
    FileView { id: kernF; path: "/proc/sys/kernel/osrelease"; blockLoading: true }
    readonly property string os: { const m = String(osF.text() || "").match(/^PRETTY_NAME="?([^"\n]+)"?/m); return m ? m[1] : "Linux"; }
    readonly property string host: String(hostF.text() || "").trim()
    readonly property string kernel: String(kernF.text() || "").trim()
    readonly property string user: Quickshell.env("USER") || ""
}
