pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// The deck's logic, no UI: the current media player (MPRIS) and the default
// audio output (PipeWire). It acts only on an explicit click, scroll or drag
// in the widget: play/pause, previous, next, set volume, mute.
// What runs: a one-second timer while something is playing (to advance the
// tape counter), a 4 Hz step timer for the reels, and, only while something
// is playing and the spectrum is on, one `cava` process reading the PipeWire
// output (24 bands, 24 frames a second, raw numbers on stdout). Its config is
// the one file written, cava.conf in the plugin's state folder. No network.
Item {
    id: svc

    property var pluginApi
    readonly property var settings: pluginApi ? pluginApi.pluginSettings : null
    function opt(key, fallback) {
        return settings && settings[key] !== undefined && settings[key] !== null ? settings[key] : fallback;
    }
    readonly property bool showReels: opt("showReels", true)
    readonly property real maxVolume: Math.max(1, Number(opt("maxVolume", 100)) / 100)
    readonly property bool showSpectrum: opt("showSpectrum", true)

    // ---------------------------------------------------------------- media
    readonly property var players: Mpris.players ? Mpris.players.values : []
    readonly property var player: {
        const ps = players || [];
        for (let i = 0; i < ps.length; i++) if (ps[i].isPlaying) return ps[i];
        return ps.length ? ps[0] : null;
    }
    readonly property bool playing: player ? player.isPlaying : false
    readonly property string title: player ? (player.trackTitle || "") : ""
    readonly property string artist: player ? (player.trackArtist || "") : ""
    readonly property string album: player ? (player.trackAlbum || "") : ""
    readonly property string source: player ? (player.identity || player.desktopEntry || "") : ""
    readonly property real length: player && player.lengthSupported ? player.length : NaN
    property real position: player && player.positionSupported ? player.position : NaN

    function toggle() { if (player && player.canTogglePlaying) player.togglePlaying(); }
    function prev() { if (player && player.canGoPrevious) player.previous(); }
    function next() { if (player && player.canGoNext) player.next(); }

    // MPRIS does not push position updates; poll it once a second while playing
    Timer {
        running: svc.playing
        repeat: true
        interval: 1000
        onTriggered: if (svc.player) { svc.player.positionChanged(); svc.position = svc.player.position; }
    }
    onPlayerChanged: position = player && player.positionSupported ? player.position : NaN

    // reels advance in steps, like a tape transport, 4 times a second
    property int reelStep: 0
    Timer {
        running: svc.playing && svc.showReels && svc.shown
        repeat: true
        interval: 250
        onTriggered: svc.reelStep = (svc.reelStep + 1) % 12
    }

    // ---------------------------------------------------------------- audio
    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: svc.sink ? [svc.sink] : [] }
    readonly property bool sinkReady: sink !== null && sink.audio !== null && sink.ready
    readonly property real volume: sinkReady ? sink.audio.volume : NaN
    readonly property bool muted: sinkReady ? sink.audio.muted : false
    readonly property string sinkName: sink ? (sink.description || sink.nickname || sink.name || "") : ""

    function setVolume(v) {
        if (!sinkReady) return;
        sink.audio.volume = Math.max(0, Math.min(maxVolume, v));
        if (sink.audio.muted && v > 0) sink.audio.muted = false;
    }
    function toggleMute() { if (sinkReady) sink.audio.muted = !sink.audio.muted; }

    function clock(sec) {
        if (!isFinite(sec) || sec < 0) return "--:--";
        const m = Math.floor(sec / 60), s = Math.floor(sec % 60);
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0");
    }

    // ---------------------------------------------------------------- spectrum
    readonly property int bandCount: 24
    property var bands: []          // 0..1 per band, low to high
    property var peaks: []          // peak-hold caps, 0..1
    property var peakAge: []
    // the host's stateDir when it gives one; the desktop host currently does
    // not, so fall back to the same documented place, $XDG_STATE_HOME/ryoku/plugins/<id>
    readonly property string stateDir: pluginApi && pluginApi.stateDir ? pluginApi.stateDir
        : (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ryoku/plugins/denno-deck"
    property bool shown: true     // false on a monitor where the widget is hidden
    readonly property bool spectrumOn: showSpectrum && playing && shown
    readonly property string cavaConf: stateDir + "/cava.conf"
    property bool confReady: false

    FileView {
        id: confF
        path: svc.cavaConf
        printErrors: false
        blockWrites: true
        onLoaded: { if (text() === svc.cavaText) svc.confReady = true; else svc.writeConf(); }
        onLoadFailed: svc.writeConf()
    }
    readonly property string cavaText: "[general]\nbars = " + bandCount + "\nframerate = 24\nautosens = 1\n"
        + "[input]\nmethod = pipewire\nsource = auto\n"
        + "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\n"
        + "bar_delimiter = 59\nframe_delimiter = 10\n"
        + "[smoothing]\nnoise_reduction = 70\n"
    // blockWrites makes setText finish before it returns, so cava can start at once
    function writeConf() { if (cavaConf) { confF.setText(cavaText); confReady = true; } }
    onCavaConfChanged: confReady = false

    Process {
        id: cava
        running: svc.spectrumOn && svc.confReady
        command: ["cava", "-p", svc.cavaConf]
        stdout: SplitParser {
            onRead: line => svc.frame(line)
        }
        onRunningChanged: if (!running) svc.clearSpectrum()
    }
    function frame(line) {
        const parts = line.split(";");
        const b = [], p = (peaks.length === bandCount) ? peaks.slice() : new Array(bandCount).fill(0);
        const age = (peakAge.length === bandCount) ? peakAge.slice() : new Array(bandCount).fill(0);
        for (let i = 0; i < bandCount; i++) {
            const v = Math.max(0, Math.min(1, (parseInt(parts[i]) || 0) / 100));
            b.push(v);
            if (v >= p[i]) { p[i] = v; age[i] = 0; }
            else if (++age[i] > 12) p[i] = Math.max(v, p[i] - 0.035);   // hold ~0.4 s, then fall
        }
        bands = b; peaks = p; peakAge = age;
    }
    function clearSpectrum() { bands = []; peaks = []; peakAge = []; }
}
