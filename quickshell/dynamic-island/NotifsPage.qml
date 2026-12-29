import Quickshell
import QtQuick
import QtQuick.Layouts

// The notification list: click one to open it, hover it to dismiss it.
Stage {
    id: page
    implicitHeight: col.implicitHeight
    onShownChanged: Notifs.see()

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 8

        ColumnLayout {
            visible: list.count === 0
            Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 12; Layout.bottomMargin: 4
            spacing: 4
            T { text: "No notifications"; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
            T { text: "New ones stay here until you dismiss them."; color: Theme.muted }
        }
        ListView {
            id: list
            visible: count > 0
            Layout.fillWidth: true; Layout.leftMargin: -8; Layout.rightMargin: -8
            implicitHeight: Math.min(350, contentHeight)   // cuts the sixth row in half, so you see there is more
            clip: true; spacing: 2
            model: ScriptModel { values: Notifs.list }
            delegate: Rectangle {
                id: item
                required property var modelData
                width: ListView.view.width; height: words.implicitHeight + 22; radius: 14
                color: ma.containsMouse || cross.containsMouse ? Theme.surface : "transparent"
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.open(item.modelData) }
                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 12 }
                    spacing: 12
                    NotifIcon { n: item.modelData; Layout.preferredWidth: 38; Layout.preferredHeight: 38; radius: 11; color: Theme.tint }
                    NotifText { id: words; n: item.modelData; Layout.fillWidth: true }
                    Icon {
                        text: "close"; font.pixelSize: 18; color: cross.containsMouse ? Theme.fg : Theme.muted
                        opacity: ma.containsMouse || cross.containsMouse ? 1 : 0
                        MouseArea { id: cross; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: item.modelData.dismiss() }
                    }
                }
            }
        }
        Rectangle {
            visible: list.count > 1
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: all.implicitWidth + 28; implicitHeight: 32; radius: 16
            color: clear.containsMouse ? Theme.surface : "transparent"
            T { id: all; anchors.centerIn: parent; text: "Clear all " + list.count; color: Theme.muted }
            MouseArea { id: clear; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.clear() }
        }
    }
}
