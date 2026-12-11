pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

// The spec sheet's data, no UI. Everything is read from the kernel's own files:
//   /proc/stat, /proc/cpuinfo, /proc/meminfo, /proc/loadavg, /proc/uptime,
//   /proc/net/dev, /proc/net/route, /sys/class/net/*/operstate,
//   /sys/class/hwmon/*/ (CPU temperature), /sys/class/drm/card*/device/
//   (GPU load, VRAM, temperature, power, fan).
// One timer, every `interval` seconds (2 by default). `df` runs once every 30 s
// for the root filesystem when disk usage is shown. Nothing is written; no
// network request is made.
Item {
    id: svc

    property var pluginApi
    readonly property var settings: pluginApi ? pluginApi.pluginSettings : null
    function opt(key, fallback) {
        return settings && settings[key] !== undefined && settings[key] !== null ? settings[key] : fallback;
    }
    readonly property int interval: Math.max(1, Number(opt("interval", 2)))
    readonly property string gpuName: String(opt("gpuName", "RADEON RX 9070"))
    readonly property bool showCores: opt("showCores", true)
    readonly property bool showDisk: opt("showDisk", true)

    // ---------------------------------------------------------------- file access
    // Each path gets its own FileView, created on first use and cached; a
    // FileView created with its path loads synchronously (blockLoading), and
    // later reads just reload it.
    property var readers: ({})
    function read(path) {
        let fv = readers[path];
        if (!fv) {
            fv = Qt.createQmlObject('import Quickshell.Io; FileView { blockLoading: true; printErrors: false }', svc, "reader");
            fv.path = path;
            readers[path] = fv;
        } else {
            fv.reload();
        }
        const t = fv.text();
        return t === undefined || t === null ? "" : String(t);
    }
    FileView { id: statF; path: "/proc/stat"; blockLoading: true }
    FileView { id: infoF; path: "/proc/cpuinfo"; blockLoading: true }
    FileView { id: memF; path: "/proc/meminfo"; blockLoading: true }
    FileView { id: loadF; path: "/proc/loadavg"; blockLoading: true }
    FileView { id: upF; path: "/proc/uptime"; blockLoading: true }
    FileView { id: netF; path: "/proc/net/dev"; blockLoading: true }
    function txt(fv) { fv.reload(); return String(fv.text() || ""); }

    // ---------------------------------------------------------------- results
    property string cpuModel: ""
    property real cpu: NaN
    property var cores: []
    property real ghz: NaN
    property real cpuTemp: NaN
    property string cpuHwmon: ""

    property string gpuDev: ""
    property string gpuHwmon: ""
    property real gpu: NaN
    property real vramUsed: NaN      // bytes
    property real vramTotal: NaN
    property real gpuEdge: NaN
    property real gpuJunction: NaN
    property real gpuPower: NaN      // W
    property real gpuFan: NaN        // rpm

    property real memTotal: NaN      // KiB
    property real memUsed: NaN
    property real memCache: NaN
    property real swapTotal: NaN
    property real swapUsed: NaN

    property real diskSize: NaN      // bytes
    property real diskUsed: NaN

    property string iface: ""
    property string ifaceState: ""
    property string vpn: ""
    property real rx: NaN            // bytes/s
    property real tx: NaN
    property real rxTotal: NaN
    property real txTotal: NaN
    property var rxHist: []
    property var txHist: []
    property real netPeak: 1

    property real uptime: NaN
    property string load: ""
    property string procs: ""
    property string kernel: ""
    property string host: ""

    property var lastCpu: null
    property var lastNet: null
    property real lastNetT: 0

    // ---------------------------------------------------------------- discovery
    function discover() {
        const m = txt(infoF).match(/model name\s*:\s*(.+)/);
        cpuModel = m ? m[1].replace(/@.*$/, "").replace(/\(R\)|\(TM\)|CPU|Processor|\d+-Core/g, "").replace(/\s+/g, " ").trim() : "";
        kernel = read("/proc/sys/kernel/osrelease").trim();
        host = read("/proc/sys/kernel/hostname").trim();
        for (let i = 0; i < 16; i++) {
            const n = read("/sys/class/hwmon/hwmon" + i + "/name").trim();
            if (n === "k10temp" || n === "coretemp" || n === "zenpower") { cpuHwmon = "/sys/class/hwmon/hwmon" + i; break; }
        }
        for (let c = 0; c < 4; c++) {
            const dev = "/sys/class/drm/card" + c + "/device";
            if (read(dev + "/gpu_busy_percent").trim() !== "") {
                gpuDev = dev;
                for (let i = 0; i < 16; i++) {
                    if (read(dev + "/hwmon/hwmon" + i + "/name").trim() !== "") { gpuHwmon = dev + "/hwmon/hwmon" + i; break; }
                }
                vramTotal = Number(read(dev + "/mem_info_vram_total"));
                break;
            }
        }
    }

    function num(path, div) {
        const t = read(path).trim();
        return t === "" ? NaN : Number(t) / (div || 1);
    }

    // ---------------------------------------------------------------- sampling
    function sample() {
        // CPU, total and per core
        const lines = txt(statF).split("\n").filter(l => l.startsWith("cpu"));
        const now = lines.map(l => {
            const f = l.trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + (f[4] || 0);
            return { total: f.reduce((a, b) => a + b, 0), idle: idle };
        });
        if (lastCpu && lastCpu.length === now.length) {
            const use = now.map((n, i) => {
                const dt = n.total - lastCpu[i].total, di = n.idle - lastCpu[i].idle;
                return dt > 0 ? Math.max(0, Math.min(1, 1 - di / dt)) : 0;
            });
            cpu = use[0];
            cores = use.slice(1);
        }
        lastCpu = now;
        const mhz = (txt(infoF).match(/cpu MHz\s*:\s*[\d.]+/g) || []).map(s => Number(s.split(":")[1]));
        if (mhz.length) ghz = mhz.reduce((a, b) => a + b, 0) / mhz.length / 1000;
        if (cpuHwmon) cpuTemp = num(cpuHwmon + "/temp1_input", 1000);

        // GPU
        if (gpuDev) {
            gpu = num(gpuDev + "/gpu_busy_percent", 100);
            vramUsed = num(gpuDev + "/mem_info_vram_used");
            if (gpuHwmon) {
                gpuEdge = num(gpuHwmon + "/temp1_input", 1000);
                gpuJunction = num(gpuHwmon + "/temp2_input", 1000);
                const p = num(gpuHwmon + "/power1_average", 1e6);
                gpuPower = isFinite(p) ? p : num(gpuHwmon + "/power1_input", 1e6);
                gpuFan = num(gpuHwmon + "/fan1_input");
            }
        }

        // memory
        const mi = {};
        txt(memF).split("\n").forEach(l => { const m = l.match(/^(\w+):\s+(\d+)/); if (m) mi[m[1]] = Number(m[2]); });
        if (mi.MemTotal) {
            memTotal = mi.MemTotal;
            memUsed = mi.MemTotal - mi.MemAvailable;
            memCache = (mi.Cached || 0) + (mi.Buffers || 0) + (mi.SReclaimable || 0);
            swapTotal = mi.SwapTotal || 0;
            swapUsed = (mi.SwapTotal || 0) - (mi.SwapFree || 0);
        }

        // network: the interface the main default route leaves by
        const route = read("/proc/net/route").split("\n").slice(1).map(l => l.trim().split(/\s+/));
        const def = route.find(r => r[1] === "00000000");
        const dev = {};
        txt(netF).split("\n").slice(2).forEach(l => {
            const m = l.match(/^\s*([^:]+):\s*(.*)$/);
            if (!m) return;
            const f = m[2].trim().split(/\s+/).map(Number);
            dev[m[1]] = { rx: f[0], tx: f[8] };
        });
        const names = Object.keys(dev).filter(n => n !== "lo");
        iface = def ? def[0] : (names.sort((a, b) => dev[b].rx - dev[a].rx)[0] || "");
        vpn = names.find(n => /^(wg|tun|tap|ppp)/.test(n) && read("/sys/class/net/" + n + "/operstate").trim() !== "down") || "";
        if (iface && dev[iface]) {
            ifaceState = read("/sys/class/net/" + iface + "/operstate").trim().toUpperCase();
            const t = Date.now() / 1000;
            const cur = dev[iface];
            rxTotal = cur.rx; txTotal = cur.tx;
            if (lastNet && lastNet.name === iface && t > lastNetT) {
                rx = Math.max(0, (cur.rx - lastNet.rx) / (t - lastNetT));
                tx = Math.max(0, (cur.tx - lastNet.tx) / (t - lastNetT));
                rxHist = rxHist.concat([rx]).slice(-96);
                txHist = txHist.concat([tx]).slice(-96);
                netPeak = Math.max(64 * 1024, ...rxHist, ...txHist);
            }
            lastNet = { name: iface, rx: cur.rx, tx: cur.tx };
            lastNetT = t;
        }

        // system
        uptime = Number(txt(upF).split(" ")[0]);
        const la = txt(loadF).trim().split(/\s+/);
        load = la.slice(0, 3).join(" ");
        procs = (la[3] || "").replace("/", " / ");
    }

    function since(sec) {
        if (!isFinite(sec)) return "—";
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60);
        return (d > 0 ? d + "d " : "") + String(h).padStart(2, "0") + "h " + String(m).padStart(2, "0") + "m";
    }

    // ---------------------------------------------------------------- disk (df)
    Process {
        id: df
        command: ["df", "-B1", "--output=size,used", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")[1];
                if (!l) return;
                const f = l.trim().split(/\s+/).map(Number);
                svc.diskSize = f[0]; svc.diskUsed = f[1];
            }
        }
    }
    property bool shown: true     // false on a monitor where the widget is hidden
    Timer { running: svc.showDisk && svc.shown; repeat: true; triggeredOnStart: true; interval: 30000; onTriggered: df.running = true }

    Component.onCompleted: { discover(); sample(); }
    Timer { running: svc.shown; repeat: true; interval: svc.interval * 1000; onTriggered: svc.sample() }
}
