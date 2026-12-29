pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The themes, the selected one and each theme's wallpaper, persisted in ~/.local/state/quickshell/.../theme.json, which the bar uses too.
// The terminals, rofi, the window borders, the lock screen and the bar follow the theme through apply-theme.sh.
Singleton {
    id: root

    readonly property var presets: JSON.parse(list.text())
    FileView { id: list; path: Quickshell.shellDir + "/themes.json"; blockLoading: true; watchChanges: true; onFileChanged: reload() }   // the bar reads it too
    readonly property var names: Object.keys(presets)
    readonly property string current: presets[store.theme] ? store.theme : "Island Black"
    readonly property var p: presets[current]

    // Animated here, once, so a theme change dyes the whole island together.
    property color bg: p.bg
    property color surface: p.surface
    property color fg: p.fg
    property color muted: p.muted
    property color accent: p.accent
    readonly property color tint: Qt.alpha(accent, 0.2)
    Behavior on bg { enabled: root.storeReady; ColorAnimation { duration: 400 } }
    Behavior on surface { enabled: root.storeReady; ColorAnimation { duration: 400 } }
    Behavior on fg { enabled: root.storeReady; ColorAnimation { duration: 400 } }
    Behavior on muted { enabled: root.storeReady; ColorAnimation { duration: 400 } }
    Behavior on accent { enabled: root.storeReady; ColorAnimation { duration: 400 } }

    readonly property string font: "Geist"
    readonly property string iconFont: "Material Symbols Rounded"
    readonly property bool calm: Application.styleHints.accessibility.motionPreference === Qt.ReducedMotion

    property alias walls: walls
    readonly property string wallpaper: storeReady ? walls.current : ""
    property bool storeReady: false

    function url(path) { return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "" }   // names may hold # ? or %
    function dirOf(name) { return Quickshell.env("HOME") + "/Pictures/Wallpapers/" + name }
    function pickOf(name) { return store.picks[name] ?? "" }
    function set(name) { if (presets[name]) store.theme = name }
    function setWallpaper(path) { store.picks = Object.assign({}, store.picks, { [current]: path }) }
    function applyToApps() { if (storeReady) Quickshell.execDetached([Quickshell.shellDir + "/apply-theme.sh", p.kitty, p.ghostty, p.bg, p.surface, p.fg, p.muted, p.accent]) }

    onStoreReadyChanged: applyToApps()
    onPChanged: applyToApps()   // not onCurrentChanged, which runs while p still holds the previous theme
    // hyprlock sources this file for $wallpaper (waybar-qs writes the same one)
    onWallpaperChanged: if (wallpaper) Quickshell.execDetached(["sh", "-c", "printf '$wallpaper = %s\\n' \"$1\" > \"$2\"", "sh", wallpaper.replace(/#/g, "##"),
                                                                Quickshell.env("HOME") + "/.local/state/qs-wallpaper.conf"])

    Walls { id: walls; dir: root.dirOf(root.current); pick: root.pickOf(root.current) }

    FileView {
        path: Quickshell.statePath("theme.json")
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.storeReady = true
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); root.storeReady = true }
        JsonAdapter { id: store; property string theme: "Island Black"; property var picks: ({}) }
    }
}
