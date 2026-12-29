pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Central place for colors, sizes and the commands the bar launches.
Singleton {
    id: root

    // ---- Colors ---- of the theme you picked, here or in the island. Without its file, or if that cannot be read, the bar's own
    readonly property var p: Object.assign({ bg: "#131313", fg: "#e6e1e3", muted: "#8f8a90", accent: "#5FC7D3" }, read(picked))
    readonly property bool themed: "surface" in p   // only a theme has one
    FileView {
        id: picked
        path: Quickshell.env("HOME") + "/.local/state/qs-theme.json"   // written by the island's apply-theme.sh
        blockLoading: true; printErrors: false                          // the bar never starts in the wrong colors
        watchChanges: true; onFileChanged: reload()
    }

    // ---- Themes ---- the list, your pick and a wallpaper for each are the island's, so both shells always show the same
    readonly property string island: Quickshell.env("HOME") + "/.config/quickshell/dynamic-island"
    readonly property var presets: read(list)      // empty without the island
    readonly property string name: { const t = read(store).theme; return themed && t in presets ? t : ""; }
    readonly property var picks: read(store).picks ?? {}
    FileView { id: list; path: root.island + "/themes.json"; blockLoading: true; printErrors: false; watchChanges: true; onFileChanged: reload() }
    FileView {
        id: store
        path: Quickshell.stateDir.replace(/[^/]+$/, Qt.md5(root.island + "/shell.qml")) + "/theme.json"
        blockLoading: true; printErrors: false
        blockWrites: true                          // two quick picks: the second one builds on the first
        watchChanges: true; onFileChanged: reload()
    }
    function read(file) { try { return JSON.parse(file.text()); } catch (e) { return {}; } }
    function keep(change) { store.setText(JSON.stringify(Object.assign(read(store), change), null, 4)); }
    function set(name) {
        const t = presets[name];
        keep({ theme: name });
        Quickshell.execDetached([island + "/apply-theme.sh", "--bar", t.kitty, t.ghostty, t.bg, t.surface, t.fg, t.muted, t.accent]);
    }
    function setPick(path) { keep({ picks: Object.assign({}, picks, { [name]: path }) }); }
    function url(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""; }   // names may hold # ? or %

    readonly property color bg:       Qt.alpha(p.bg, 0.8)
    readonly property color popupBg:  Qt.alpha(p.bg, 0.94)
    readonly property color border:   "#33ffffff"
    readonly property color hover:    "#22ffffff"
    readonly property color text:     p.fg
    readonly property color muted:    p.muted
    readonly property color accent:   p.accent
    readonly property color warn:     "#f38ba8"

    // ---- Sizes / font ----
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    readonly property int radius: 8
    readonly property int barHeight: 40
    readonly property int numWorkspaces: 10

    // ---- Commands (edit to taste) ----
    readonly property var launcherCmd: ["rofi", "-show", "drun"]
    readonly property var settingsCmd: ["hyprmod"]            // or ["sh", "-c", "~/.config/quickshell/ryoku-bar/scripts/settings.sh"]
    readonly property var mixerCmd:    ["pavucontrol"]
    readonly property var btManagerCmd: ["blueman-manager"]
    readonly property var netEditorCmd: ["nm-connection-editor"] // fallback if nm-applet's menu isn't in the tray

    readonly property var lockCmd:     ["hyprlock"]
    readonly property var logoutCmd:   ["sh", "-c",
    "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"]
    readonly property var suspendCmd:  ["systemctl", "suspend"]
    readonly property var rebootCmd:   ["systemctl", "reboot"]
    readonly property var shutdownCmd: ["systemctl", "poweroff"]
}
