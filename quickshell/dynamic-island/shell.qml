//@ pragma IconTheme Papirus-Dark
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// Entry point: one island per monitor + IPC (`qs -c dynamic-island ipc call island toggle`).
ShellRoot {
    id: root
    signal toggleReq()
    signal pageReq(string name)
    signal menuReq(string name)

    IpcHandler {
        target: "island"
        function toggle(): void { root.toggleReq() }
        function theme(name: string): void { Theme.set(name) }
        function themes(): string { return Theme.names.join("\n") }
    }

    IpcHandler {
        target: "settings"   // the same words as the bar: ipc call settings openPage display
        function openPage(name: string): void { root.pageReq(name.toLowerCase()) }
    }
    IpcHandler { target: "power"; function toggle(): void { root.menuReq("power") } }
    IpcHandler { target: "clipboard"; function toggle(): void { root.menuReq("clipboard") } }
    IpcHandler { target: "wallpaper"; function toggle(): void { picker.active = !picker.active && Displays.left === 0 } }   // a question about a display is answered first

    // cliphist only knows what it is handed. The bar starts the same pair, and it outlives both shells, so look first.
    Component.onCompleted: Quickshell.execDetached(["sh", "-c",
        "pgrep -xa wl-paste | grep -q cliphist || { wl-paste --type text --watch cliphist store & wl-paste --type image --watch cliphist store & }"])

    Variants {
        model: Quickshell.screens
        delegate: Wallpaper { required property var modelData; screen: modelData }
    }

    LazyLoader { id: picker; WallPicker { onDone: picker.active = false } }

    Variants {
        model: Quickshell.screens
        delegate: Island {
            id: isl
            required property var modelData
            screen: modelData
            onExpandedChanged: if (expanded) picker.active = false   // one of the two at a time
            Connections { target: picker; function onActiveChanged() { if (picker.active) isl.expanded = false } }
            Connections {
                target: root; enabled: isl.screen.name === Hyprland.focusedMonitor?.name && Displays.left === 0   // a question about a display is answered first
                function onToggleReq() { if (isl.expanded) isl.expanded = false; else isl.openPage("") }
                function onPageReq(name) { isl.openPage(name) }
                function onMenuReq(name) { isl.toggle(name) }
            }
        }
    }
}
