pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "monitors.js" as Mon

// Brightness, night light, displays, and which workspaces live where. What is saved goes into the bar's own settings.json,
// so both shells agree and neither forgets what you told the other.
Singleton {
    id: root
    readonly property int numWorkspaces: 10   // as many as the bar shows

    function refresh() { light.running = true; look.running = true }

    // ---------- brightness ----------
    property int brightness: 0   // percent
    function setBrightness(p) { brightness = Math.max(1, p); if (!throttle.running) throttle.start() }
    Timer { id: throttle; interval: 60; onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "set", root.brightness + "%"]) }   // not for every pixel of a drag
    Process { id: light; command: ["brightnessctl", "-m"]   // intel_backlight,backlight,19200,20%,96000
        stdout: StdioCollector { onStreamFinished: root.brightness = parseInt(text.split(",")[3]) || 0 } }
    Connections { target: Notifs; function onBrightness(v) { root.brightness = Math.round(v * 100) } }   // the brightness keys

    // ---------- saved ----------
    FileView {
        id: file
        path: Quickshell.stateDir.replace(/[^/]+$/, Qt.md5("/etc/xdg/quickshell/waybar-qs/shell.qml")) + "/settings.json"
        onLoaded: { if (saved.nightOn) night.running = true; root.refresh() }
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); root.refresh() }
        onAdapterUpdated: later.restart()
        // shortcut: writing drops keys that are not listed here, so a new one in the bar's SettingsWindow.qml must be added here too
        JsonAdapter {
            id: saved
            property bool nightOn: false
            property int nightTemp: 4500       // kelvin
            property var monitorSpecs: ({})    // { output: { mode, scale } }, so a display that was off comes back the same
            property var workspaceMap: ({})    // { "1": "eDP-1", "6": "HDMI-A-1" }
        }
    }
    Timer { id: later; interval: 500; onTriggered: file.writeAdapter() }   // one write after a drag

    // ---------- night light: gammastep holds the tint while it runs ----------
    readonly property bool nightOn: saved.nightOn
    readonly property int nightTemp: saved.nightTemp
    property bool again: false
    function setNight(on) { saved.nightOn = on; night.running = on }
    function setWarmth(kelvin) { saved.nightTemp = kelvin; if (nightOn) warm.restart() }
    Timer { id: warm; interval: 200; onTriggered: if (night.running) { root.again = true; night.running = false } }   // restart once the slider rests
    Process {
        id: night
        // gammastep outlives the shell that started it: clear a leftover, then become the new one
        command: ["sh", "-c", 'pkill -x gammastep; exec gammastep -O "$1"', "sh", String(root.nightTemp)]
        onRunningChanged: if (!running && root.again) { root.again = false; running = root.nightOn }
        onExited: code => { if (!running && code !== 0) saved.nightOn = false }   // it could not start: do not claim it is on
    }

    // ---------- displays ----------
    property var monitors: []       // `hyprctl monitors all -j`
    property var workspaces: []     // the ones that exist now
    property string main: ""        // the others extend, mirror or make way for this one
    property string problem: ""     // what Hyprland did not like
    property var before: null       // the last layout you said yes to
    property int left: 0            // seconds until a change you did not confirm undoes itself
    property string tuned: ""       // the display whose resolution, refresh rate or scale you changed, until you keep or undo it
    property string placed: ""      // displays and map as Hyprland last heard them
    readonly property var outputs: Mon.activeOutputs(monitors, main)   // the ones showing a picture of their own, main first
    readonly property string layout: {
        const mode = Mon.currentMode(monitors)
        return mode !== "extend" ? mode : (monitors.find(m => m.name !== main)?.x ?? 0) < (monitors.find(m => m.name === main)?.x ?? 0) ? "left" : "right"
    }
    function mirrored(m) { return Mon.mirrorSource(monitors, m) }

    function setLayout(to) {   // "left", "right", "mirror" or "single"
        if (monitors.length > 1) attempt(Mon.buildLua(monitors, to === "mirror" || to === "single" ? to : "extend", main, saved.monitorSpecs, to))
    }
    function tune(to) {   // { width, height, refreshRate, scale }, or some of them, for the main display
        tuned = main
        attempt(Mon.restoreLua(Mon.changed(monitors, main, to), saved.monitorSpecs, monitors))
    }
    function attempt(lua) {
        if (left === 0) before = monitors
        arrange.lua = lua
        arrange.running = true
        left = 15; tick.restart()
    }
    function keep() {
        tick.stop(); left = 0; before = null
        if (tuned) { store.output = tuned; store.running = true }
        tuned = ""
    }
    function undo() {
        if (before) { arrange.lua = Mon.restoreLua(before, saved.monitorSpecs, monitors); arrange.running = true }
        tuned = ""
        keep()
    }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: if (--root.left <= 0) root.undo() }   // the question may be on a screen that went dark

    // What you keep goes into HyprMod's file, or the next reload or login would forget it. Hyprland reloads when that file changes, which would
    // also drop a layout like "Only HDMI-A-1", so it looks away for the second the writing takes.
    Process {
        id: store
        property string output
        command: ["sh", "-c", 'hyprctl eval "$1" >/dev/null; hyprctl monitors all -j', "sh",
            'if not hl.get_config("misc.disable_autoreload") then hl.config({ misc = { disable_autoreload = true } }); '
            + 'hl.timer(function() hl.config({ misc = { disable_autoreload = false } }) end, { timeout = 1000, type = "oneshot" }) end']
        stdout: StdioCollector { onStreamFinished: {
            try { root.monitors = JSON.parse(text) } catch (e) { return }
            const m = root.monitors.find(m => m.name === store.output && root.outputs.includes(m.name))   // it may be unplugged by now
            rules.reload()
            const old = rules.text()
            if (m && old) rules.setText(Mon.savedRule(old, m))
        } }
    }
    FileView {
        id: rules
        path: Quickshell.env("HOME") + "/.config/hypr/hyprland-gui.lua"
        preload: false; blockAllReads: true   // read at that moment: HyprMod may have written it too
        printErrors: false                    // without HyprMod there is no such file, and a change lasts until the next reload
        onSaveFailed: root.problem = "Could not write " + path
    }

    // a workspace lives on its saved display while that is connected, else on the main one
    function home(id) { const m = saved.workspaceMap[String(id)]; return outputs.includes(m) ? m : main }
    function move(id, output) {
        const map = {}
        for (let i = 1; i <= numWorkspaces; i++) map[String(i)] = i === id ? output : home(i)
        setMap(map)
    }
    function splitEvenly() { setMap(Mon.splitEvenly(outputs, numWorkspaces)) }
    function allOnMain() { setMap(Mon.allOn(main, numWorkspaces)) }
    function setMap(map) { saved.workspaceMap = map; place() }
    function place() {
        const now = outputs.join() + JSON.stringify(saved.workspaceMap)
        if (now === placed || outputs.length < 2) return
        placed = now
        assign.lua = Mon.workspaceLua(saved.workspaceMap, outputs, workspaces)
        if (assign.lua) assign.running = true
    }

    Process {
        id: look
        command: ["sh", "-c", "hyprctl monitors all -j; echo ---; hyprctl workspaces -j"]
        stdout: StdioCollector { onStreamFinished: {
            let mons
            try { const parts = text.split("\n---\n"); mons = JSON.parse(parts[0]); root.workspaces = JSON.parse(parts[1]).map(w => ({ id: w.id, monitor: w.monitor })) } catch (e) { return }
            root.monitors = mons
            saved.monitorSpecs = Mon.updateSpecs(mons, saved.monitorSpecs)
            if (!mons.some(m => m.name === root.main)) {
                const on = mons.filter(m => !m.disabled && !root.mirrored(m))
                root.main = (on.find(m => m.name.startsWith("eDP")) ?? on[0] ?? mons[0])?.name ?? ""
            }
            const rescue = Mon.rescueLua(mons, saved.monitorSpecs)   // the only display that was on got unplugged
            if (rescue) { arrange.lua = rescue; arrange.running = true } else root.place()
        } }
    }
    component Eval: Process {
        property string lua
        command: ["hyprctl", "eval", lua]
        stdout: StdioCollector { onStreamFinished: { const t = text.trim(); root.problem = t === "ok" ? "" : t; settle.restart() } }
    }
    Eval { id: arrange }
    Eval { id: assign }
    Timer { id: settle; interval: 600; onTriggered: look.running = true }   // Hyprland needs a moment
    Connections { target: Hyprland; function onRawEvent(e) { if (/^monitor(added|removed)/.test(e.name)) settle.restart() } }
}
