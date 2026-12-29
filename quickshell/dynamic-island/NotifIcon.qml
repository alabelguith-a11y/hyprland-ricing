import Quickshell
import Quickshell.Widgets
import QtQuick

// Notification image, else app icon, else a bell.
ClippingRectangle {
    id: root
    property var n
    readonly property string src: {
        const image = n?.image ?? "", byName = image.startsWith("image://icon/")
        if (image && !byName) return image
        const icon = byName ? image.slice(13) : n?.appIcon ?? ""   // a name may be missing from the icon theme, so look it up
        return icon.includes("/") ? icon : icon && Quickshell.iconPath(icon, true)
    }
    radius: 10
    color: Theme.surface
    Icon { anchors.centerIn: parent; visible: img.status !== Image.Ready; text: "notifications"; filled: true; color: Theme.accent }
    Image { id: img; anchors.fill: parent; source: root.src; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true }
}
