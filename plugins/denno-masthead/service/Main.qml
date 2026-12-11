pragma ComponentBehavior: Bound

import QtQuick

// Masthead logic, no UI: the time and the calendar facts the masthead prints.
// What runs: one timer per second (per minute when seconds are hidden). It
// reads nothing from disk, runs no program, and makes no network request.
Item {
    id: svc

    property var pluginApi
    readonly property var settings: pluginApi ? pluginApi.pluginSettings : null
    function opt(key, fallback) {
        return settings && settings[key] !== undefined && settings[key] !== null ? settings[key] : fallback;
    }
    readonly property bool showSeconds: opt("showSeconds", true)
    readonly property bool clock24: opt("clock24", true)

    property date now: new Date()

    // 和風月名: the traditional month names, still printed on Japanese calendars
    readonly property var months: [
        ["睦月", "MUTSUKI"], ["如月", "KISARAGI"], ["弥生", "YAYOI"], ["卯月", "UZUKI"],
        ["皐月", "SATSUKI"], ["水無月", "MINAZUKI"], ["文月", "FUMIZUKI"], ["葉月", "HAZUKI"],
        ["長月", "NAGATSUKI"], ["神無月", "KANNAZUKI"], ["霜月", "SHIMOTSUKI"], ["師走", "SHIWASU"]
    ]
    readonly property var days: [
        ["日", "日曜日", "SUNDAY"], ["月", "月曜日", "MONDAY"], ["火", "火曜日", "TUESDAY"],
        ["水", "水曜日", "WEDNESDAY"], ["木", "木曜日", "THURSDAY"], ["金", "金曜日", "FRIDAY"],
        ["土", "土曜日", "SATURDAY"]
    ]

    readonly property var day: days[now.getDay()]
    readonly property var month: months[now.getMonth()]
    readonly property int year: now.getFullYear()
    readonly property int dayOfYear: {
        const start = new Date(now.getFullYear(), 0, 0);
        return Math.floor((now - start - (now.getTimezoneOffset() - start.getTimezoneOffset()) * 60000) / 86400000);
    }
    readonly property int daysInYear: (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0 ? 366 : 365
    readonly property int isoWeek: {
        const d = new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
        const dn = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dn);
        const y0 = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil(((d - y0) / 86400000 + 1) / 7);
    }
    readonly property string tz: {
        const m = now.toString().match(/\(([^)]+)\)/) || now.toString().match(/GMT[+-]\d{4}/);
        const off = -now.getTimezoneOffset();
        const sign = off >= 0 ? "+" : "-";
        const a = Math.abs(off);
        return "UTC" + sign + String(Math.floor(a / 60)).padStart(2, "0") + ":" + String(a % 60).padStart(2, "0");
    }

    Timer {
        running: true
        repeat: true
        triggeredOnStart: true
        // wake on the next whole second (or minute), so the display never lags
        interval: svc.showSeconds ? 1000 - (new Date().getMilliseconds()) : 60000 - (new Date().getSeconds() * 1000)
        onTriggered: { svc.now = new Date(); interval = svc.showSeconds ? 1000 - svc.now.getMilliseconds() : 60000 - svc.now.getSeconds() * 1000 - svc.now.getMilliseconds(); }
    }
}
