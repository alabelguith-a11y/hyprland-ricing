import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

// Bluetooth on/off, device list (click = pair / connect / disconnect) and scan.
// Used by the bar's Bluetooth popup and the settings window.
ColumnLayout {
    id: panel

    property string heading: "Bluetooth"
    signal done()   // asks the host to close (after launching the manager)

    readonly property var adapter: Bluetooth.defaultAdapter

    Layout.fillWidth: true
    spacing: 6

    RowLayout {
        Layout.fillWidth: true
        Lbl { text: panel.heading; font.bold: true; Layout.fillWidth: true }
        Toggle {
            checked: !!panel.adapter && panel.adapter.enabled
            onToggled: if (panel.adapter) panel.adapter.enabled = !panel.adapter.enabled
        }
    }

    Lbl {
        visible: !panel.adapter
        text: "No Bluetooth adapter found"
        color: Theme.muted
    }

    Repeater {
        model: panel.adapter ? panel.adapter.devices : null
        delegate: Rectangle {
            id: dev
            required property var modelData
            visible: modelData.paired || modelData.connected
                     || (panel.adapter && panel.adapter.discovering)
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 6
            color: devMouse.containsMouse ? Theme.hover : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                Lbl {
                    text: dev.modelData.name || dev.modelData.address
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    color: dev.modelData.connected ? Theme.accent : Theme.text
                }
                Lbl {
                    color: Theme.muted
                    text: (dev.modelData.batteryAvailable
                           ? Math.round(dev.modelData.battery * 100) + "%  " : "")
                          + (dev.modelData.connected ? "connected"
                             : dev.modelData.paired ? "paired" : "new")
                }
            }
            MouseArea {
                id: devMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (!dev.modelData.paired) dev.modelData.pair();
                    else dev.modelData.connected = !dev.modelData.connected;
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Btn {
            text: panel.adapter && panel.adapter.discovering ? "Stop scan" : "Scan"
            onClicked: if (panel.adapter) panel.adapter.discovering = !panel.adapter.discovering
        }
        Btn { text: "Manager"; onClicked: { panel.done(); Quickshell.execDetached(Theme.btManagerCmd); } }
    }
}
