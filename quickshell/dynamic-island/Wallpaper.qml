import Quickshell
import Quickshell.Wayland
import QtQuick

// Draws Theme.wallpaper behind everything (falls back to the theme's bg color while the folder is empty).
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "dynamic-island-wallpaper"

    component Wall: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
    }
    Wall { id: base }
    Connections { target: Theme.walls; function onCountChanged() { if (Theme.walls.count === 0) base.source = "" } }
    Wall {   // the next wallpaper fades in over the current one
        id: next
        source: Theme.url(Theme.wallpaper)
        opacity: 0
        onStatusChanged: if (status === Image.Ready) fade.restart()
    }
    NumberAnimation {
        id: fade; target: next; property: "opacity"; from: 0; to: 1; duration: 600; easing.type: Easing.InOutQuad
        onFinished: { base.source = next.source; next.opacity = 0 }
    }
}
