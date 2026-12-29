import Quickshell
import QtQuick
import QtQuick.Layouts

// A menu as the app hands it over, line by line. A submenu unfolds below its line.
ColumnLayout {
    id: list
    property var handle: null
    signal done()
    Layout.fillWidth: true
    spacing: 0

    QsMenuOpener { id: opener; menu: list.handle }
    Repeater {
        model: opener.children
        ColumnLayout {
            id: entry
            required property var modelData
            property bool open: false
            spacing: 0
            Rectangle { visible: entry.modelData.isSeparator; Layout.fillWidth: true; Layout.topMargin: 6; Layout.bottomMargin: 6; implicitHeight: 1; color: Qt.alpha(Theme.fg, 0.09) }
            Rectangle {
                visible: !entry.modelData.isSeparator; enabled: entry.modelData.enabled
                Layout.fillWidth: true; Layout.leftMargin: -8; Layout.rightMargin: -8
                implicitHeight: 36; radius: 12
                color: area.containsMouse ? Theme.surface : "transparent"
                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    T { text: entry.modelData.text; color: entry.modelData.enabled ? Theme.fg : Theme.muted; Layout.fillWidth: true }
                    Icon {
                        text: entry.modelData.hasChildren ? (entry.open ? "expand_less" : "expand_more") : entry.modelData.checkState === Qt.Checked ? "check" : ""
                        color: entry.modelData.hasChildren ? Theme.muted : Theme.accent; font.pixelSize: 18
                    }
                }
                MouseArea {
                    id: area
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: if (entry.modelData.hasChildren) entry.open = !entry.open; else { entry.modelData.triggered(); list.done() }
                }
            }
            Loader {   // by its file name, because a type cannot contain itself
                active: entry.open; visible: active; source: "AppMenu.qml"
                Layout.fillWidth: true; Layout.leftMargin: 16
                onLoaded: { item.handle = entry.modelData; item.done.connect(list.done) }
            }
        }
    }
}
