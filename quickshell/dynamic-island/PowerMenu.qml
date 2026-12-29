import QtQuick

// Lock, leave or switch off: the arrows and Enter, the letter under each, or a click. Commands and letters are the bar's.
Stage {
    id: menu
    required property var island
    readonly property var ways: [
        { icon: "lock", name: "Lock", key: "L", cmd: ["hyprlock"] },
        { icon: "logout", name: "Log out", key: "E", cmd: ["sh", "-c", "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"] },
        { icon: "bedtime", name: "Suspend", key: "S", cmd: ["systemctl", "suspend"] },
        { icon: "restart_alt", name: "Reboot", key: "R", cmd: ["systemctl", "reboot"] },
        { icon: "power_settings_new", name: "Shut down", key: "P", cmd: ["systemctl", "poweroff"] }
    ]
    property int at: 0
    implicitWidth: row.implicitWidth + 24; implicitHeight: row.implicitHeight + 24
    onShownChanged: if (shown) { at = 0; row.forceActiveFocus() }   // Enter alone never does more than lock

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4
        Keys.onLeftPressed: menu.at = (menu.at + menu.ways.length - 1) % menu.ways.length
        Keys.onRightPressed: menu.at = (menu.at + 1) % menu.ways.length
        Keys.onPressed: e => {
            const way = [Qt.Key_Return, Qt.Key_Enter].includes(e.key) ? menu.ways[menu.at] : menu.ways.find(w => w.key === e.text.toUpperCase())
            if (way) menu.island.run(way.cmd)
        }
        Repeater {
            model: menu.ways
            Rectangle {
                id: tile
                required property var modelData
                required property int index
                readonly property bool here: menu.at === index   // the pointer does not move it: it may just happen to rest on Reboot
                implicitWidth: 84; implicitHeight: 88; radius: 18
                color: here ? Theme.tint : area.containsMouse ? Theme.surface : "transparent"
                scale: area.pressed ? 0.97 : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
                Column {
                    anchors.centerIn: parent
                    spacing: 3
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData.icon; filled: tile.here; font.pixelSize: 26; color: tile.here ? Theme.accent : Theme.fg }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData.name; font.weight: tile.here ? Font.DemiBold : Font.Medium; color: tile.here ? Theme.accent : Theme.fg }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData.key; font.pixelSize: 11; color: tile.here ? Theme.accent : Theme.muted }
                }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: menu.island.run(tile.modelData.cmd) }
            }
        }
    }
}
