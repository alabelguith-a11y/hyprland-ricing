import Quickshell.Widgets
import QtQuick

// A desktop in miniature: the wallpaper, a terminal in the theme's colors, and the island (or the bar) on top.
ClippingRectangle {
    id: root
    property var preset            // an entry of Theme.presets
    property bool bar: false       // the bar on top instead of the island
    property string wall           // image path
    radius: 10
    color: preset.bg

    Image {
        anchors.fill: parent
        source: Theme.url(root.wall)
        sourceSize: Qt.size(400, 225); fillMode: Image.PreserveAspectCrop; asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }
    Rectangle {
        visible: !root.bar
        anchors.horizontalCenter: parent.horizontalCenter; y: 4
        width: 38; height: 9; radius: 4.5; color: root.preset.bg
        Row {
            anchors.centerIn: parent; spacing: 3
            Rectangle { width: 7; height: 3; radius: 1.5; color: root.preset.accent }
            Rectangle { width: 12; height: 3; radius: 1.5; color: root.preset.fg }
        }
    }
    Rectangle {
        anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
        width: 44; height: 26; radius: 4; color: root.preset.bg
        Column {
            x: 5; y: 5; spacing: 3
            Repeater {
                model: [[root.preset.accent, 9, root.preset.fg, 16], [root.preset.muted, 22, "transparent", 0], [root.preset.accent, 5, root.preset.fg, 8]]
                Row { required property var modelData; spacing: 2
                    Rectangle { width: modelData[1]; height: 3; radius: 1.5; color: modelData[0] }
                    Rectangle { width: modelData[3]; height: 3; radius: 1.5; color: modelData[2] } }
            }
        }
    }
    Rectangle { visible: root.bar; width: parent.width; height: 11; color: Qt.alpha(root.preset.bg, 0.8)
        Row { x: 5; anchors.verticalCenter: parent.verticalCenter; spacing: 3
            Repeater { model: 5; Rectangle { required property int index; width: 5; height: 4; radius: 2; color: index === 1 ? root.preset.accent : root.preset.muted } } }
        Rectangle { anchors.centerIn: parent; width: 22; height: 4; radius: 2; color: root.preset.fg } }
    Rectangle { anchors.fill: parent; radius: root.radius; color: "transparent"; border.color: Qt.alpha(Theme.fg, 0.12) }
}
