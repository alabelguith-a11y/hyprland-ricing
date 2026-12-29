// Settings window: gear button on the bar, or
//   qs -p /etc/xdg/quickshell/waybar-qs/shell.qml ipc call settings toggle
//   qs -p /etc/xdg/quickshell/waybar-qs/shell.qml ipc call settings openPage network
// Pages: Display, Sound, Network, Bluetooth, Power, Notifications, Appearance.
// Needs: brightnessctl, gammastep, networkmanager (nmcli), power-profiles-daemon.
// Saved state (night light, remembered display modes): Quickshell.statePath("settings.json").

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import "monitors.js" as Mon

Scope {
    id: root

    required property var wallpaper   // Wallpaper instance from shell.qml (Appearance page)

    property bool open: false
    property int page: 0
    readonly property var pages: [
        { icon: "", name: "Display" },
        { icon: "", name: "Sound" },
        { icon: "", name: "Network" },
        { icon: "", name: "Bluetooth" },
        { icon: "", name: "Power" },
        { icon: "", name: "Notifications" },
        { icon: "", name: "Appearance" }
    ]

    function refresh() {
        brightGet.running = true;
        monList.running = true;
        wifiRadio.running = true;
        wifiList.running = true;
        profGet.running = true;
    }

    onOpenChanged: if (open) refresh()
    onPageChanged: {
        refresh();
        if (pages[page].name === "Notifications") NotifStore.unread = 0;
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.open = !root.open; }
        function open(): void   { root.open = true; }
        function close(): void  { root.open = false; }
        // e.g. `ipc call settings openPage network`
        function openPage(name: string): void {
            const i = root.pages.findIndex(p => p.name.toLowerCase() === name.toLowerCase());
            if (i >= 0) root.page = i;
            root.open = true;
        }
    }

    // ================= Display: brightness =================
    property int brightness: 0      // percent
    property int brightPending: -1

    Process {
        id: brightGet
        command: ["brightnessctl", "-m"]   // intel_backlight,backlight,19200,20%,96000
        stdout: StdioCollector { onStreamFinished: root.brightness = parseInt(text.split(",")[3]) || 0 }
    }
    function setBrightness(p) {
        brightness = p;
        brightPending = p;
        if (!brightThrottle.running) brightThrottle.start();   // at most one brightnessctl per 60 ms while dragging
    }
    Timer {
        id: brightThrottle
        interval: 60
        onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "set", root.brightPending + "%"])
    }

    // ================= saved state =================
    FileView {
        id: stateFile
        path: Quickshell.statePath("settings.json")
        onLoaded: if (saved.nightOn) nightProc.running = true      // restore night light on start
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter(); }
        onAdapterUpdated: saveLater.restart()

        JsonAdapter {
            id: saved
            property bool nightOn: false
            property int nightTemp: 4500       // Kelvin
            property var monitorSpecs: ({})    // { output: { mode, scale } } so switched-off displays come back the same
            property var workspaceMap: ({})    // { "1": "eDP-1", "6": "HDMI-A-1" } which monitor each workspace lives on
        }
    }
    Timer { id: saveLater; interval: 500; onTriggered: stateFile.writeAdapter() }   // one write after a slider drag

    // ================= Display: night light (gammastep holds the tint while it runs) =================
    property alias nightOn: saved.nightOn
    property alias nightTemp: saved.nightTemp

    Process {
        id: nightProc
        // clears a gammastep left behind by a previous shell (it outlives qs), then becomes the new one via exec.
        // shortcut: also stops a gammastep you run yourself; drop the pkill if you add a gammastep daemon.
        command: ["sh", "-c", 'pkill -x gammastep; exec gammastep -O "$1"', "sh", String(root.nightTemp)]
        // restart with the new temperature only when applyNight() asked for it,
        // so a gammastep that fails to start does not respawn in a loop
        onRunningChanged: if (!running && root.nightRestart) { root.nightRestart = false; running = true; }
        onExited: exitCode => { if (!running && !root.nightRestart && exitCode !== 0 && root.nightOn) root.nightOn = false; }   // failed to start: flip the toggle back
    }
    property bool nightRestart: false
    // keybind: qs -p /etc/xdg/quickshell/waybar-qs/shell.qml ipc call nightlight toggle
    IpcHandler {
        target: "nightlight"
        function toggle(): void { root.setNight(!root.nightOn); }
        function on(): void     { root.setNight(true); }
        function off(): void    { root.setNight(false); }
    }
    function setNight(on) {
        nightOn = on;
        nightProc.running = on;
    }
    function applyNight() {
        if (!nightOn) return;
        nightRestart = true;
        nightProc.running = false;   // onRunningChanged starts it again with nightTemp
    }

    // ================= Display: monitor layout (hyprctl eval + monitors.js) =================
    property var monitors: []          // `hyprctl monitors all -j`
    property string mainMon: ""        // anchor for extend, source for mirror, the one kept on for "only"
    property string extendSide: "right"
    property string displayError: ""
    property var revertSnap: null      // `monitors` from before the last change, restored on revert
    property int revertLeft: 0         // seconds until an unconfirmed change is reverted
    readonly property string displayMode: Mon.currentMode(monitors)
    property alias workspaceMap: saved.workspaceMap
    property var liveWorkspaces: []    // `hyprctl workspaces -j`
    readonly property var outputs: Mon.activeOutputs(monitors, mainMon)   // monitors showing their own image, main first
    property string wsAppliedKey: ""   // outputs + map last pushed to Hyprland

    Process {
        id: monList
        command: ["sh", "-c", "hyprctl monitors all -j; echo ---; hyprctl workspaces -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let mons, wss;
                try {
                    const parts = text.split("\n---\n");
                    mons = JSON.parse(parts[0]);
                    wss = JSON.parse(parts[1]).map(w => ({ id: w.id, monitor: w.monitor }));
                } catch (e) { return; }
                root.monitors = mons;
                root.liveWorkspaces = wss;
                saved.monitorSpecs = Mon.updateSpecs(mons, saved.monitorSpecs);
                if (!mons.some(m => m.name === root.mainMon)) {
                    const on = mons.filter(m => !m.disabled && Mon.mirrorSource(mons, m) === "");
                    const internal = on.find(m => m.name.startsWith("eDP"));
                    root.mainMon = (internal || on[0] || mons[0] || { name: "" }).name;
                }
                const rescue = Mon.rescueLua(mons, saved.monitorSpecs);
                if (rescue !== "") root.evalLua(rescue);   // the only display that was on got unplugged
                else root.applyWorkspaces(false);           // displays changed: put workspaces back on their monitors
            }
        }
    }
    Process {
        id: wsApply
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                if (t !== "ok" && t !== "") root.displayError = t;
                monLater.restart();
            }
        }
    }

    // push the workspace → monitor map to Hyprland; `force` after an edit, otherwise only when outputs or map changed
    function applyWorkspaces(force) {
        const key = outputs.join(",") + JSON.stringify(saved.workspaceMap);
        if ((!force && key === wsAppliedKey) || outputs.length < 2) return;
        wsAppliedKey = key;
        const lua = Mon.workspaceLua(saved.workspaceMap, outputs, liveWorkspaces);
        if (lua === "" || wsApply.running) return;
        wsApply.command = ["hyprctl", "eval", lua];
        wsApply.running = true;
    }
    // current owner of a workspace: its saved monitor if connected, otherwise the main one
    function wsOwner(id) {
        const m = saved.workspaceMap[String(id)];
        return m && outputs.includes(m) ? m : mainMon;
    }
    function assignWorkspace(id, output) {
        // first edit starts from what the bar shows now, so every workspace gets a rule
        const map = Object.assign(Mon.allOn(mainMon, Theme.numWorkspaces), saved.workspaceMap);
        for (let i = 1; i <= Theme.numWorkspaces; i++) if (!outputs.includes(map[String(i)])) map[String(i)] = mainMon;
        map[String(id)] = output;
        saved.workspaceMap = map;
        applyWorkspaces(true);
    }
    function setWorkspaceMap(map) {
        saved.workspaceMap = map;
        applyWorkspaces(true);
    }
    Process {
        id: monApply
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim();
                root.displayError = t === "ok" || t === "" ? "" : t;
                monLater.restart();
            }
        }
    }
    Timer { id: monLater; interval: 600; onTriggered: monList.running = true }   // let Hyprland settle, then re-read

    // plug / unplug: refresh the list (and run the rescue check above)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name.startsWith("monitoradded") || event.name.startsWith("monitorremoved")) monLater.restart();
        }
    }

    function evalLua(lua) {
        monApply.command = ["hyprctl", "eval", lua];
        monApply.running = true;
    }
    function setDisplayMode(mode) {
        if (monitors.length < 2 || mainMon === "") return;
        if (revertLeft === 0) revertSnap = monitors;   // keep the last confirmed layout
        evalLua(Mon.buildLua(monitors, mode, mainMon, saved.monitorSpecs, extendSide));
        revertLeft = 15;
        revertTick.restart();
    }
    function keepDisplay() { revertLeft = 0; revertTick.stop(); revertSnap = null; }
    function revertDisplay() {
        revertTick.stop();
        revertLeft = 0;
        if (revertSnap) evalLua(Mon.restoreLua(revertSnap, saved.monitorSpecs, monitors));
        revertSnap = null;
    }
    // GNOME-style safety: an unconfirmed change undoes itself, e.g. when the window ended up on a screen that went dark
    Timer {
        id: revertTick
        interval: 1000
        repeat: true
        onTriggered: if (--root.revertLeft <= 0) root.revertDisplay()
    }
    Component.onCompleted: {
        monList.running = true;                          // remember display modes / run the rescue check from start
        if (saved.nightOn) nightProc.running = true;     // hot reload keeps the loaded state but fires no onLoaded
    }

    // ================= Network: Wi-Fi via nmcli =================
    property bool wifiOn: false
    property var networks: []       // [{ ssid, signal, secure, active, saved }]
    property string wifiStatus: ""  // last result / error line
    property string askSsid: ""     // network currently asking for a password
    property bool rescan: false

    // nmcli -t escapes ':' and '\' inside fields with a backslash
    function splitTerse(line) {
        const out = [""];
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) out[out.length - 1] += line[++i];
            else if (c === ":") out.push("");
            else out[out.length - 1] += c;
        }
        return out;
    }

    function parseWifi(text) {
        const parts = text.split("\n---\n");
        const saved = (parts[0] || "").split("\n").map(splitTerse)
            .filter(f => f[1] === "802-11-wireless").map(f => f[0]);
        const byName = {};
        for (const line of (parts[1] || "").split("\n")) {
            const f = splitTerse(line);
            if (f.length < 4 || f[3] === "") continue;     // hidden networks have no SSID
            const n = { ssid: f[3], signal: parseInt(f[1]) || 0, secure: f[2] !== "" && f[2] !== "--",
                        active: f[0] === "*", saved: saved.includes(f[3]) };
            const old = byName[n.ssid];
            if (!old || n.active || (!old.active && n.signal > old.signal)) byName[n.ssid] = n;
        }
        networks = Object.values(byName).sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
        rescan = false;
    }

    Process {
        id: wifiRadio
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiOn = text.trim() === "enabled" }
    }
    Process {
        id: wifiList
        command: ["sh", "-c", "nmcli -t -f NAME,TYPE connection show; echo ---; " +
                  "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan " + (root.rescan ? "yes" : "auto")]
        stdout: StdioCollector { onStreamFinished: root.parseWifi(text) }
    }
    Process {
        id: wifiAct
        stdout: StdioCollector { id: actOut }
        stderr: StdioCollector { id: actErr }
        onExited: exitCode => {
            root.wifiStatus = exitCode === 0 ? "" : (actErr.text || actOut.text).trim().split("\n").pop();
            wifiList.running = true;
        }
    }
    function nmcli(args) {
        wifiStatus = "Working…";
        wifiAct.command = ["nmcli"].concat(args);
        wifiAct.running = true;
    }
    function setWifi(on) {
        wifiOn = on;
        if (!on) networks = [];
        Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"]);
        if (on) wifiLater.restart();
    }
    Timer { id: wifiLater; interval: 2500; onTriggered: wifiList.running = true }   // let the radio come up first

    // shortcut: assumes the saved connection is named after its SSID (nmcli's default); match by SSID property if you rename profiles.
    function clickNetwork(n) {
        askSsid = "";
        if (n.active) nmcli(["connection", "down", "id", n.ssid]);
        else if (n.saved) nmcli(["connection", "up", "id", n.ssid]);
        else if (!n.secure) nmcli(["device", "wifi", "connect", n.ssid]);
        else askSsid = n.ssid;
    }
    // shortcut: the password is passed as an nmcli argument, so other local users could see it in `ps` for the second it runs; fine on a single-user laptop.
    function connectWithPassword(ssid, pw) {
        askSsid = "";
        nmcli(["device", "wifi", "connect", ssid, "password", pw]);
    }

    // ================= Power: profiles =================
    property string profile: ""

    Process {
        id: profGet
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector { onStreamFinished: root.profile = text.trim() }
    }
    function setProfile(p) {
        profile = p;
        Quickshell.execDetached(["powerprofilesctl", "set", p]);
    }

    // ================= UI =================
    PanelWindow {
        id: win
        visible: root.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-settings"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        color: "#99000000"

        onVisibleChanged: if (visible) keys.forceActiveFocus()

        MouseArea { anchors.fill: parent; onClicked: root.open = false }   // click outside = close

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(820, win.width - 80)
            height: Math.min(560, win.height - 80)
            radius: Theme.radius + 4
            color: Theme.popupBg
            border.color: Theme.border
            border.width: 1

            MouseArea { anchors.fill: parent }   // clicks on the window don't close it

            FocusScope {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) { root.open = false; event.accepted = true; }
                    else if (event.key === Qt.Key_Up && (event.modifiers & Qt.ControlModifier))
                        root.page = Math.max(0, root.page - 1);
                    else if (event.key === Qt.Key_Down && (event.modifiers & Qt.ControlModifier))
                        root.page = Math.min(root.pages.length - 1, root.page + 1);
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 0

                    // ---- sidebar ----
                    Rectangle {
                        Layout.fillHeight: true
                        Layout.preferredWidth: 200
                        radius: Theme.radius + 4
                        color: "#0dffffff"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            Lbl {
                                text: "  Settings"
                                font.bold: true
                                font.pixelSize: 16
                                color: Theme.accent
                                Layout.leftMargin: 8
                                Layout.topMargin: 4
                                Layout.bottomMargin: 10
                            }
                            Repeater {
                                model: root.pages
                                delegate: Rectangle {
                                    id: tab
                                    required property var modelData
                                    required property int index
                                    readonly property bool current: root.page === index
                                    Layout.fillWidth: true
                                    implicitHeight: 36
                                    radius: 8
                                    color: current ? Theme.hover : tabMouse.containsMouse ? "#11ffffff" : "transparent"
                                    border.width: current ? 1 : 0
                                    border.color: Theme.accent

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        spacing: 10
                                        Lbl {
                                            text: tab.modelData.icon
                                            color: tab.current ? Theme.accent : Theme.muted
                                            Layout.preferredWidth: 18
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        Lbl {
                                            text: tab.modelData.name
                                            color: tab.current ? Theme.text : Theme.muted
                                            Layout.fillWidth: true
                                        }
                                        Lbl {   // unread badge on Notifications
                                            visible: tab.modelData.name === "Notifications" && NotifStore.unread > 0
                                            text: NotifStore.unread
                                            color: Theme.accent
                                            font.pixelSize: 11
                                            Layout.rightMargin: 10
                                        }
                                    }
                                    MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.page = tab.index }
                                }
                            }
                            Item { Layout.fillHeight: true }
                            Lbl {
                                text: "Esc close  ·  Ctrl+↑↓ pages"
                                color: Theme.muted
                                font.pixelSize: 10
                                Layout.leftMargin: 8
                            }
                        }
                    }

                    // ---- pages ----
                    StackLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.margins: 22
                        currentIndex: root.page

                        // Display
                        SettingsPage {
                            title: "Display"

                            Lbl { text: "Displays"; color: Theme.muted }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: root.monitors
                                    delegate: Rectangle {
                                        id: mon
                                        required property var modelData
                                        readonly property bool isMain: root.mainMon === modelData.name
                                        readonly property string mirrors: Mon.mirrorSource(root.monitors, modelData)
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        implicitHeight: 64
                                        radius: 8
                                        color: monMouse.containsMouse ? Theme.hover : "#0dffffff"
                                        border.width: isMain ? 2 : 1
                                        border.color: isMain ? Theme.accent : Theme.border
                                        opacity: modelData.disabled ? 0.55 : 1

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 2
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Lbl {
                                                    text: (mon.modelData.name.startsWith("eDP") ? "\uf109  " : "\uf108  ") + mon.modelData.name
                                                    font.bold: true
                                                    color: mon.isMain ? Theme.accent : Theme.text
                                                    Layout.fillWidth: true
                                                }
                                                Lbl { visible: mon.isMain && root.monitors.length > 1; text: "main"; color: Theme.accent; font.pixelSize: 11 }
                                            }
                                            Lbl {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                color: Theme.muted
                                                font.pixelSize: 11
                                                text: mon.modelData.disabled ? "off"
                                                      : mon.mirrors !== "" ? "mirroring " + mon.mirrors
                                                      : mon.modelData.width + "×" + mon.modelData.height + " @ "
                                                        + Math.round(mon.modelData.refreshRate) + " Hz  ·  ×" + mon.modelData.scale
                                            }
                                            Lbl {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                color: Theme.muted
                                                font.pixelSize: 10
                                                text: mon.modelData.description
                                            }
                                        }
                                        MouseArea {
                                            id: monMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: root.mainMon = mon.modelData.name
                                        }
                                    }
                                }
                            }
                            Lbl {
                                visible: root.monitors.length < 2
                                text: "Connect another display to extend, mirror or use a single screen."
                                color: Theme.muted
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                visible: root.monitors.length > 1
                                Layout.fillWidth: true
                                spacing: 8
                                Btn { text: "\uf0db  Extend"; active: root.displayMode === "extend"; onClicked: root.setDisplayMode("extend") }
                                Btn { text: "\uf0c5  Mirror " + root.mainMon; active: root.displayMode === "mirror"; onClicked: root.setDisplayMode("mirror") }
                                Btn { text: "\uf2d0  Only " + root.mainMon; active: root.displayMode === "single"; onClicked: root.setDisplayMode("single") }
                            }
                            RowLayout {
                                visible: root.monitors.length > 1 && root.displayMode === "extend"
                                Layout.fillWidth: true
                                spacing: 8
                                Lbl { text: "Other displays go to the"; color: Theme.muted }
                                Btn {
                                    text: "Left"
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: 80
                                    active: root.extendSide === "left"
                                    onClicked: { root.extendSide = "left"; root.setDisplayMode("extend"); }
                                }
                                Btn {
                                    text: "Right"
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: 80
                                    active: root.extendSide === "right"
                                    onClicked: { root.extendSide = "right"; root.setDisplayMode("extend"); }
                                }
                                Lbl { text: "of " + root.mainMon; color: Theme.muted; Layout.fillWidth: true }
                            }
                            Rectangle {   // confirm or auto-revert the last layout change
                                visible: root.revertLeft > 0
                                Layout.fillWidth: true
                                implicitHeight: 44
                                radius: 8
                                color: "#14ffffff"
                                border.color: Theme.accent
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 8
                                    spacing: 8
                                    Lbl { text: "Keep this layout?  Reverting in " + root.revertLeft + " s"; Layout.fillWidth: true }
                                    Btn { text: "Keep"; active: true; Layout.fillWidth: false; Layout.preferredWidth: 80; onClicked: root.keepDisplay() }
                                    Btn { text: "Revert"; Layout.fillWidth: false; Layout.preferredWidth: 80; onClicked: root.revertDisplay() }
                                }
                            }
                            Lbl {
                                visible: root.displayError !== ""
                                text: root.displayError
                                color: Theme.warn
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }

                            Lbl { text: "Workspaces"; color: Theme.muted; Layout.topMargin: 10 }
                            Lbl {
                                visible: root.outputs.length < 2
                                text: "With two or more displays extended, choose here which workspaces live on each."
                                color: Theme.muted
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            Repeater {   // one row per display: click a number to move that workspace there
                                model: root.outputs.length > 1 ? root.outputs : []
                                delegate: RowLayout {
                                    id: wsRow
                                    required property string modelData
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Lbl {
                                        text: wsRow.modelData
                                        color: wsRow.modelData === root.mainMon ? Theme.accent : Theme.text
                                        elide: Text.ElideRight
                                        Layout.preferredWidth: 96
                                    }
                                    Repeater {
                                        model: Theme.numWorkspaces
                                        delegate: Rectangle {
                                            id: chip
                                            required property int index
                                            readonly property int wsId: index + 1
                                            readonly property bool here: root.wsOwner(wsId) === wsRow.modelData
                                            implicitWidth: 28
                                            implicitHeight: 26
                                            radius: 6
                                            color: here ? Theme.accent : chipMouse.containsMouse ? Theme.hover : "transparent"
                                            border.color: here ? Theme.accent : Theme.border
                                            Lbl {
                                                anchors.centerIn: parent
                                                text: chip.wsId
                                                color: chip.here ? "#131313" : Theme.muted
                                                font.bold: chip.here
                                            }
                                            MouseArea {
                                                id: chipMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: if (!chip.here) root.assignWorkspace(chip.wsId, wsRow.modelData)
                                            }
                                        }
                                    }
                                    Item { Layout.fillWidth: true }
                                }
                            }
                            RowLayout {
                                visible: root.outputs.length > 1
                                Layout.fillWidth: true
                                spacing: 8
                                Btn { text: "Split evenly"; onClicked: root.setWorkspaceMap(Mon.splitEvenly(root.outputs, Theme.numWorkspaces)) }
                                Btn { text: "All on " + root.mainMon; onClicked: root.setWorkspaceMap(Mon.allOn(root.mainMon, Theme.numWorkspaces)) }
                            }

                            Lbl { text: "Brightness"; color: Theme.muted; Layout.topMargin: 10 }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Lbl { text: ""; color: Theme.accent; Layout.preferredWidth: 20 }
                                VolumeSlider {
                                    Layout.fillWidth: true
                                    value: root.brightness / 100
                                    onMoved: v => root.setBrightness(Math.max(1, Math.round(v * 100)))   // never fully black
                                }
                                Lbl { text: root.brightness + "%"; color: Theme.muted; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 10
                                Lbl { text: "Night light"; Layout.fillWidth: true }
                                Toggle { checked: root.nightOn; onToggled: root.setNight(!root.nightOn) }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                opacity: root.nightOn ? 1 : 0.5
                                Lbl { text: ""; color: Theme.accent; Layout.preferredWidth: 20 }
                                VolumeSlider {   // right = warmer, 6500 K → 2500 K
                                    Layout.fillWidth: true
                                    value: (6500 - root.nightTemp) / 4000
                                    onMoved: v => root.nightTemp = Math.round((6500 - v * 4000) / 100) * 100
                                    onReleased: root.applyNight()
                                }
                                Lbl { text: root.nightTemp + "K"; color: Theme.muted; Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight }
                            }
                        }

                        // Sound
                        SettingsPage {
                            title: "Sound"
                            AudioPanel { onDone: root.open = false }
                        }

                        // Network
                        SettingsPage {
                            title: "Network"

                            RowLayout {
                                Layout.fillWidth: true
                                Lbl { text: "Wi-Fi"; font.bold: true; Layout.fillWidth: true }
                                Toggle { checked: root.wifiOn; onToggled: root.setWifi(!root.wifiOn) }
                            }
                            Lbl {
                                visible: root.wifiStatus !== ""
                                text: root.wifiStatus
                                color: Theme.muted
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            Lbl {
                                visible: root.wifiOn && root.networks.length === 0
                                text: wifiList.running ? "Scanning…" : "No networks found"
                                color: Theme.muted
                            }

                            Repeater {
                                model: root.wifiOn ? root.networks : []
                                delegate: ColumnLayout {
                                    id: net
                                    required property var modelData
                                    readonly property bool asking: root.askSsid === modelData.ssid
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 36
                                        radius: 6
                                        color: netMouse.containsMouse ? Theme.hover : "transparent"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 10
                                            Lbl {   // signal strength
                                                text: net.modelData.signal > 75 ? "󰤨"
                                                      : net.modelData.signal > 50 ? "󰤥"
                                                      : net.modelData.signal > 25 ? "󰤢" : "󰤟"
                                                color: net.modelData.active ? Theme.accent : Theme.text
                                                font.pixelSize: 16
                                            }
                                            Lbl {
                                                text: net.modelData.ssid
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                                color: net.modelData.active ? Theme.accent : Theme.text
                                            }
                                            Lbl {
                                                text: (net.modelData.active ? "connected" : net.modelData.saved ? "saved" : "")
                                                      + (net.modelData.secure ? "  " : "")
                                                color: Theme.muted
                                            }
                                        }
                                        MouseArea {
                                            id: netMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: root.clickNetwork(net.modelData)
                                        }
                                    }

                                    RowLayout {   // password prompt for new secured networks
                                        visible: net.asking
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 8
                                        spacing: 8
                                        onVisibleChanged: if (visible) { pw.text = ""; pw.forceActiveFocus(); }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 30
                                            radius: 6
                                            color: Theme.hover
                                            border.color: Theme.border
                                            TextInput {
                                                id: pw
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                echoMode: TextInput.Password
                                                color: Theme.text
                                                selectionColor: Theme.accent
                                                font { family: Theme.fontFamily; pixelSize: Theme.fontSize }
                                                verticalAlignment: TextInput.AlignVCenter
                                                clip: true
                                                onAccepted: if (text !== "") root.connectWithPassword(net.modelData.ssid, text)
                                                Text {
                                                    visible: pw.text === ""
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Password"
                                                    color: Theme.muted
                                                    font: pw.font
                                                }
                                            }
                                        }
                                        Btn {
                                            text: "Connect"
                                            Layout.fillWidth: false
                                            Layout.preferredWidth: implicitWidth
                                            onClicked: if (pw.text !== "") root.connectWithPassword(net.modelData.ssid, pw.text)
                                        }
                                        Btn { text: "Cancel"; Layout.fillWidth: false; Layout.preferredWidth: implicitWidth; onClicked: root.askSsid = "" }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                spacing: 8
                                Btn { text: "Rescan"; onClicked: { root.rescan = true; wifiList.running = true; } }
                                Btn { text: "Connection editor"; onClicked: { root.open = false; Quickshell.execDetached(Theme.netEditorCmd); } }
                            }
                        }

                        // Bluetooth
                        SettingsPage {
                            title: "Bluetooth"
                            BluetoothPanel { heading: "Enabled"; onDone: root.open = false }
                        }

                        // Power
                        SettingsPage {
                            title: "Power"

                            Lbl { text: "Power profile"; color: Theme.muted }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: [
                                        { id: "power-saver", label: "  Saver" },
                                        { id: "balanced",    label: "  Balanced" },
                                        { id: "performance", label: "  Performance" }
                                    ]
                                    delegate: Btn {
                                        required property var modelData
                                        text: modelData.label
                                        active: root.profile === modelData.id
                                        onClicked: root.setProfile(modelData.id)
                                    }
                                }
                            }
                            Lbl {
                                visible: root.profile === "" && !profGet.running
                                text: "power-profiles-daemon is not running"
                                color: Theme.muted
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 10
                                Lbl { text: "Auto lock / sleep (hypridle)"; Layout.fillWidth: true }
                                Toggle { checked: Idle.active; onToggled: Idle.toggle() }
                            }

                            Lbl {
                                readonly property var bat: UPower.displayDevice
                                visible: !!bat && bat.isPresent && bat.isLaptopBattery
                                Layout.topMargin: 10
                                color: Theme.muted
                                text: !bat ? "" : "Battery  " + Math.round(bat.percentage * 100) + "%  ·  "
                                      + (bat.state === UPowerDeviceState.Charging ? "charging"
                                         : bat.state === UPowerDeviceState.FullyCharged ? "full"
                                         : bat.timeToEmpty > 0 ? Math.floor(bat.timeToEmpty / 3600) + " h "
                                           + Math.floor(bat.timeToEmpty % 3600 / 60) + " min left" : "discharging")
                            }
                        }

                        // Notifications
                        SettingsPage {
                            title: "Notifications"
                            NotificationList { heading: "History" }
                        }

                        // Appearance
                        SettingsPage {
                            title: "Appearance"

                            Lbl { visible: themes.count > 0; text: "Theme, for the whole desktop"; color: Theme.muted }
                            GridLayout {
                                visible: themes.count > 0
                                columns: 3; columnSpacing: 8; rowSpacing: 8
                                Repeater {
                                    id: themes
                                    model: Object.keys(Theme.presets)
                                    delegate: Rectangle {   // the middle of the bar, in the colors you would get
                                        id: tile
                                        required property string modelData
                                        readonly property var look: Theme.presets[modelData]
                                        readonly property bool current: Theme.name === modelData
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        implicitHeight: 50
                                        radius: Theme.radius
                                        color: look.bg
                                        border.width: current ? 2 : 1
                                        border.color: current || tileMouse.containsMouse ? look.accent : Theme.border

                                        Lbl { x: 12; y: 8; text: tile.modelData; color: tile.look.fg; font.bold: tile.current }
                                        Row {
                                            x: 12; y: 32; spacing: 6
                                            Repeater {
                                                model: [[24, tile.look.accent], [8, tile.look.fg], [8, Qt.alpha(tile.look.muted, 0.4)], [8, Qt.alpha(tile.look.muted, 0.4)]]
                                                Rectangle { required property var modelData; width: modelData[0]; height: 8; radius: 4; color: modelData[1] }
                                            }
                                        }
                                        Lbl { visible: tile.current; anchors { right: parent.right; bottom: parent.bottom; margins: 10 } text: "\uf00c"; color: tile.look.accent }
                                        MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true; onClicked: Theme.set(tile.modelData) }
                                    }
                                }
                            }

                            Lbl { text: "Wallpaper, from " + root.wallpaper.wallDir.replace(Quickshell.env("HOME"), "~"); color: Theme.muted; Layout.topMargin: 10 }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: width * 9 / 16
                                    radius: Theme.radius
                                    color: "#222222"
                                    border.color: Theme.border
                                    clip: true
                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        source: Theme.url(root.wallpaper.current)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        sourceSize: Qt.size(800, 450)
                                    }
                                }
                                Btn { text: "Change wallpaper"; onClicked: { root.open = false; root.wallpaper.open = true; } }
                                Btn { text: "Random"; onClicked: root.wallpaper.randomPick() }
                            }

                            Lbl { text: "Shell to use (also at login)"; color: Theme.muted; Layout.topMargin: 10 }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                FileView { id: shellChoice; path: Quickshell.env("HOME") + "/.local/state/qs-active-shell"; watchChanges: true; onFileChanged: reload() }
                                Repeater {
                                    model: [
                                        { id: "waybar-qs",      label: "  waybar-qs" },
                                        { id: "dynamic-island", label: "  Dynamic Island" }
                                    ]
                                    delegate: Btn {
                                        required property var modelData
                                        text: modelData.label
                                        active: (shellChoice.text().trim() || "waybar-qs") === modelData.id
                                        onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/quickshell/shell-switch.sh", modelData.id])
                                    }
                                }
                            }

                            Lbl { text: "More Hyprland options"; color: Theme.muted; Layout.topMargin: 10 }
                            Btn { text: "Open HyprMod"; onClicked: { root.open = false; Quickshell.execDetached(Theme.settingsCmd); } }
                        }
                    }
                }
            }
        }
    }
}
