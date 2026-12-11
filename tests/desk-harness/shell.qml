// Renders the whole Dennō desktop composition off-screen-ish: the main plate
// at 1920×1080 with every built widget at its placement, each with a mocked
// pluginApi, then saves a PNG and quits. Nothing is installed.
//
//   OUT=/tmp/desk.png qs -p tests/desk-harness          (from the project folder)
//   ONLY=denno-spec  ... renders one widget
//   SETTINGS='{"denno-spec":{"interval":2}}'
import QtQuick
import Quickshell

ShellRoot {
    id: shell
    readonly property string root: Quickshell.env("DENNO") || (Quickshell.env("PWD") + "")
    readonly property string build: root + "/build"
    readonly property var place: JSON.parse(Quickshell.env("PLACE") || "{}")
    readonly property var settings: JSON.parse(Quickshell.env("SETTINGS") || "{}")
    readonly property string only: Quickshell.env("ONLY") || ""
    readonly property var ids: ["denno-masthead", "denno-spec", "denno-deck", "denno-index"]
        .filter(i => only === "" || only === i)

    FloatingWindow {
        id: win
        implicitWidth: 1920
        implicitHeight: 1080
        color: "#0F0E0D"
        title: "denno-desk-harness"

        // the stage is always 1920×1080; it is scaled to fit whatever size the
        // compositor gives the window, and grabbed at full size
        Item {
            id: stage
            width: 1920; height: 1080
            transformOrigin: Item.TopLeft
            scale: Math.min(win.width / 1920, win.height / 1080)
            Image {
                anchors.fill: parent
                source: "file://" + shell.build + "/plates/" + (Quickshell.env("PLATE") || "wall.png")
                fillMode: Image.PreserveAspectCrop
                smooth: true
            }
            // the bar's footprint, so the composition is judged with it
            Rectangle { width: parent.width; height: 30; color: "#0F0E0D"; opacity: 0.94
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: "#C9962E" } }

            Repeater {
                model: shell.ids
                Item {
                    id: slot
                    required property string modelData
                    readonly property string dir: shell.build + "/plugins/" + modelData
                    readonly property var pos: shell.place[modelData] || { x: 0, y: 0 }
                    x: pos.x; y: pos.y
                    QtObject {
                        id: api
                        property var mainInstance: svc.item
                        property var pluginSettings: shell.settings[slot.modelData] || ({})
                        property string pluginDir: slot.dir
                        property string stateDir: Quickshell.env("STATE") || "/tmp"
                        function saveSetting(k, v) { console.log("saveSetting", slot.modelData, k, v) }
                        function togglePanel() {}
                    }
                    Loader { id: svc; source: "file://" + slot.dir + "/service/Main.qml"; onLoaded: item.pluginApi = api }
                    Loader {
                        active: svc.status === Loader.Ready
                        source: "file://" + slot.dir + "/content/Widget.qml"
                        onLoaded: { item.pluginApi = api; item.active = true; item.density = "compact"; }
                    }
                }
            }
        }

        Timer {
            interval: Number(Quickshell.env("DELAY") || 4500)
            running: true
            onTriggered: stage.grabToImage(r => {
                r.saveToFile(Quickshell.env("OUT") || "/tmp/denno-desk.png");
                console.log("HARNESS SAVED");
                Qt.quit();
            })
        }
    }
}
