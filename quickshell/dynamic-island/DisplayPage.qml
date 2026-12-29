import QtQuick
import QtQuick.Layouts
import "monitors.js" as Mon

// Brightness, night light, the attached displays and their settings, how they are arranged, and which workspaces live on each.
SubPage {
    id: page
    title: "Display"
    property string open: ""   // the setting whose choices show
    readonly property var desk: Displays.monitors.slice().sort((a, b) => a.disabled - b.disabled || a.x - b.x)   // as they stand on your desk

    Level {
        Layout.fillWidth: true
        value: Displays.brightness / 100; icon: "light_mode"
        onMoved: v => Displays.setBrightness(Math.round(v * 100))
    }
    Line { icon: "nightlight"; name: "Night light"; end: "switch"; on: Displays.nightOn; onClicked: Displays.setNight(!Displays.nightOn) }
    Level {
        visible: Displays.nightOn
        Layout.fillWidth: true
        value: (6500 - Displays.nightTemp) / 4000; label: Displays.nightTemp + " K"; icon: "thermostat"
        water: Qt.rgba(1, 0.98 - 0.36 * value, 0.98 - 0.7 * value, 1)   // the color of the light you get
        onMoved: v => Displays.setWarmth(Math.round(65 - v * 40) * 100)
    }
    RowLayout {   // the ringed one is main: its settings are below, and the others extend it, mirror it or make way for it
        Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 14; Layout.bottomMargin: 6
        spacing: 20
        Repeater {
            model: page.desk
            Item {
                id: mon
                required property var modelData
                readonly property bool main: Displays.main === modelData.name
                readonly property string copies: Displays.mirrored(modelData)
                implicitWidth: 146; implicitHeight: 122
                Rectangle { anchors { fill: mini; margins: -4 } radius: 14; color: "transparent"; border.width: 2; border.color: mon.main ? Theme.accent : "transparent" }
                Mini { id: mini; width: parent.width; height: 82; preset: Theme.p; wall: Theme.wallpaper; opacity: mon.modelData.disabled ? 0.35 : 1 }
                Column {
                    anchors { top: mini.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: mon.modelData.name; color: mon.main ? Theme.accent : Theme.fg; font.weight: Font.DemiBold }
                    T { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 12; color: Theme.muted; tabular: true
                        text: mon.modelData.disabled ? "Off" : mon.copies ? "Shows " + mon.copies : mon.modelData.width + " × " + mon.modelData.height + ", " + Math.round(mon.modelData.refreshRate) + " Hz" }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Displays.main = mon.modelData.name }
            }
        }
    }
    Choice {
        visible: page.desk.length > 1
        Layout.fillWidth: true
        model: [["left", "Extend left"], ["right", "Extend right"], ["mirror", "Mirror"], ["single", "Only " + Displays.main]]
        current: Displays.layout
        onPicked: to => { Displays.setLayout(to); page.island.expanded = false }   // the pill asks whether to keep it, on every screen that is left
    }
    T { visible: text !== ""; text: Displays.problem; wrapMode: Text.WordWrap; Layout.fillWidth: true }

    Repeater {   // the main one, while it shows a picture of its own
        model: page.desk.filter(m => m.name === Displays.main && Displays.outputs.includes(m.name))
        ColumnLayout {
            id: own
            required property var modelData
            readonly property var modes: Mon.resolutions(modelData)
            readonly property var rates: modes.find(r => r.width === modelData.width && r.height === modelData.height)?.rates ?? []
            readonly property real rate: rates.length ? Mon.nearest(rates, modelData.refreshRate) : modelData.refreshRate
            function hz(r) { return (rates.some(o => o !== r && Math.round(o) === Math.round(r)) ? r : Math.round(r)) + " Hz" }   // 59.94 only where there is a 60 too
            readonly property var settings: [   // choices: [label, whether it is the one you have, what it changes] each
                { icon: "aspect_ratio", name: "Resolution", now: modelData.width + " × " + modelData.height, columns: 3,
                    choices: modes.map(r => [r.width + " × " + r.height, r.rates === rates, { width: r.width, height: r.height,
                        refreshRate: Mon.nearest(r.rates, modelData.refreshRate), scale: Mon.nearest(Mon.scales(r.width, r.height), modelData.scale) }]) },
                { icon: "speed", name: "Refresh rate", now: hz(rate), columns: 5,
                    choices: rates.map(r => [hz(r), r === rate, { refreshRate: r }]) },
                { icon: "zoom_in", name: "Scale", now: Math.round(modelData.scale * 100) + "%", columns: 5,
                    choices: Mon.scales(modelData.width, modelData.height).map(s => [Math.round(s * 100) + "%", Math.abs(s - modelData.scale) < 0.001, { scale: s }]) }
            ]
            spacing: 2
            T {
                text: /^(eDP|LVDS|DSI)/.test(own.modelData.name) ? "Built-in screen" : [own.modelData.make, own.modelData.model].join(" ").trim() || own.modelData.name
                color: Theme.muted; Layout.fillWidth: true
            }
            Repeater {   // what it is now, and a click shows what else it can be
                model: own.settings
                ColumnLayout {
                    id: set
                    required property var modelData
                    readonly property bool open: page.open === modelData.name
                    spacing: 4
                    onHeightChanged: if (open) page.reveal(set)
                    Line {
                        icon: set.modelData.icon; name: set.modelData.name; note: set.modelData.now
                        fixed: set.modelData.choices.length < 2; end: set.open ? "expand_less" : "expand_more"
                        onClicked: page.open = set.open ? "" : name
                    }
                    Grid {
                        id: grid
                        visible: set.open
                        Layout.fillWidth: true; Layout.leftMargin: 46; Layout.bottomMargin: 6
                        columns: set.modelData.columns; spacing: 2
                        Repeater {
                            model: set.modelData.choices
                            Chip {
                                required property var modelData
                                width: Math.floor(grid.width / grid.columns) - 2
                                text: modelData[0]; here: modelData[1]
                                onClicked: if (!here) { Displays.tune(modelData[2]); page.island.expanded = false }   // the pill asks here too
                            }
                        }
                    }
                }
            }
        }
    }

    T {
        visible: page.desk.length < 2
        text: "Connect another display to extend, mirror or use a single screen."
        color: Theme.muted; Layout.fillWidth: true
    }
    T {
        visible: page.desk.length > 1
        text: Displays.outputs.length > 1 ? "Workspaces on each display" : "Extend the displays to choose which workspaces live on each."
        color: Theme.muted; Layout.fillWidth: true; Layout.topMargin: 8
    }
    Repeater {
        model: Displays.outputs.length > 1 ? Displays.outputs : []
        RowLayout {
            id: lane
            required property string modelData
            spacing: 2
            T { text: lane.modelData; color: lane.modelData === Displays.main ? Theme.accent : Theme.fg; Layout.preferredWidth: 96 }
            Repeater {
                model: Displays.numWorkspaces
                Chip {
                    required property int index
                    Layout.fillWidth: true
                    text: index + 1; here: Displays.home(index + 1) === lane.modelData
                    onClicked: Displays.move(index + 1, lane.modelData)
                }
            }
        }
    }
    RowLayout {
        visible: Displays.outputs.length > 1
        Layout.topMargin: 2
        spacing: 8
        Btn { text: "Split evenly"; onClicked: Displays.splitEvenly() }
        Btn { text: "All on " + Displays.main; onClicked: Displays.allOnMain() }
    }
}
