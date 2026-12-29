import Quickshell.Widgets
import QtQuick

// A picture with really rounded corners, album art mostly, or an icon while there is none.
ClippingRectangle {
    id: root
    property string source
    property string icon: "music_note"
    color: Theme.surface
    Icon { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: root.icon; font.pixelSize: root.width * 0.45; color: Theme.muted }
    Image { id: img; anchors.fill: parent; source: root.source; sourceSize: Qt.size(256, 256); fillMode: Image.PreserveAspectCrop; asynchronous: true }
}
