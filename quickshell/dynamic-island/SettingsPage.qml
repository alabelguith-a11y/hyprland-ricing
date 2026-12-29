import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// Everything the bar's settings window has: a line for each thing with what it is doing now, and a page behind those that need more.
Stage {
    id: page
    required property var island
    readonly property var parts: ({ network: network, bluetooth: bluetooth, sound: sound, display: display, power: power, shell: shell, app: app })
    readonly property string sub: island.sub
    property string kept           // the page you leave is still there while it fades out
    implicitHeight: (sub ? part : lines).implicitHeight
    onSubChanged: if (sub) kept = sub
    onShownChanged: if (shown) Displays.refresh()

    // Built when the island first opens, not at login: by the time you get here Wi-Fi and Bluetooth have answered.
    Connections { target: page.island; function onExpandedChanged() { lines.active = true } }

    Stage {
        shown: !page.sub
        width: page.width; height: lines.height
        Loader { id: lines; active: false; width: parent.width; sourceComponent: ColumnLayout {
            readonly property var net: Networking.devices.values.find(d => d.type === DeviceType.Wifi)?.networks.values.find(n => n.connected) ?? null
            readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
            readonly property var devices: adapter?.devices.values.filter(d => d.connected) ?? []
            readonly property var bat: UPower.displayDevice
            spacing: 2

            Line {
                icon: on ? "wifi" : "wifi_off"; name: "Wi-Fi"; end: "chevron_right"
                on: Networking.wifiEnabled; note: !on ? "Off" : net?.name ?? "Not connected"
                flips: true; onFlipped: Networking.wifiEnabled = !Networking.wifiEnabled
                onClicked: page.island.sub = "network"
            }
            Line {
                icon: on ? "bluetooth" : "bluetooth_disabled"; name: "Bluetooth"; end: "chevron_right"
                on: adapter?.enabled ?? false; note: !adapter ? "No adapter" : !on ? "Off" : devices.length === 0 ? "On" : devices.length === 1 ? devices[0].name : devices.length + " devices"
                flips: !!adapter; onFlipped: adapter.enabled = !adapter.enabled
                onClicked: page.island.sub = "bluetooth"
            }
            Line {
                icon: page.island.volIcon; name: "Sound"; end: "chevron_right"
                on: icon !== "volume_off"; note: page.island.muted ? "Muted" : Math.round(page.island.vol * 100) + "%"
                flips: true; onFlipped: page.island.mute()
                onClicked: page.island.sub = "sound"
            }
            Line { icon: "do_not_disturb_on"; name: "Do not disturb"; end: "switch"; on: Notifs.dnd; onClicked: Notifs.dnd = !Notifs.dnd }
            Line { icon: "light_mode"; name: "Display"; end: "chevron_right"; note: Displays.brightness + "%"; onClicked: page.island.sub = "display" }
            Line {
                icon: bat.state === UPowerDeviceState.Charging ? "battery_charging_full" : bat.isLaptopBattery ? "battery_full" : "bolt"; name: "Power"; end: "chevron_right"
                note: bat.isLaptopBattery ? Math.round(bat.percentage * 100) + "%" : ""
                onClicked: page.island.sub = "power"
            }
            Line { icon: "toolbar"; name: "Shell"; end: "chevron_right"; note: "Dynamic Island"; onClicked: page.island.sub = "shell" }
            Line { icon: "tune"; name: "Hyprland options"; end: "open_in_new"; onClicked: page.island.run(["hyprmod"]) }
            Line {   // the tray: a click opens the app, a right click its menu. Last, because it comes and goes
                id: tray
                property var aimed: null
                visible: page.island.apps.length > 0
                icon: "apps"; name: aimed ? page.island.nameOf(aimed) : "Background apps"; fixed: true
                Row {
                    anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: ScriptModel { values: page.island.apps }
                        Rectangle {
                            id: entry
                            required property var modelData
                            width: 34; height: 34; radius: 17
                            color: area.containsMouse ? Theme.surface : "transparent"
                            IconImage { anchors.centerIn: parent; implicitSize: 20; source: entry.modelData.icon }
                            MouseArea {
                                id: area
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onContainsMouseChanged: tray.aimed = containsMouse ? entry.modelData : null
                                onClicked: e => {
                                    if (e.button === Qt.RightButton || entry.modelData.onlyMenu) { page.island.app = entry.modelData; page.island.sub = "app"; return }
                                    if (e.button === Qt.MiddleButton) entry.modelData.secondaryActivate(); else entry.modelData.activate()
                                    page.island.expanded = false
                                }
                            }
                        }
                    }
                }
            }
        } }
    }
    Stage {
        id: behind
        shown: !!page.sub
        width: page.width; height: part.height
        Loader { id: part; active: page.visible && (behind.shown || behind.visible); width: parent.width; sourceComponent: page.parts[page.sub || page.kept] }
    }
    Component { id: network; NetworkPage { island: page.island } }
    Component { id: bluetooth; BluetoothPage { island: page.island } }
    Component { id: sound; SoundPage { island: page.island } }
    Component { id: display; DisplayPage { island: page.island } }
    Component { id: power; PowerPage { island: page.island } }
    Component { id: shell; ShellPage { island: page.island } }
    Component { id: app; AppPage { island: page.island } }
}
