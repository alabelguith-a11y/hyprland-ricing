import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts

// Bluetooth: a click connects a device or lets it go. New ones show up while you search, and a click pairs them.
SubPage {
    id: page
    title: "Bluetooth"
    switchable: !!adapter; on: adapter?.enabled ?? false
    onSwitched: adapter.enabled = !adapter.enabled

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool searching: on && adapter.discovering
    readonly property var all: !on ? [] : adapter.devices.values.slice().sort((a, b) => a.name.localeCompare(b.name))   // by name only: a click must not move the lines under the pointer
    readonly property var yours: all.filter(d => d.paired || d.connected)
    readonly property var found: all.filter(d => !yours.includes(d) && (d.pairing || searching && d.name.replace(/-/g, ":") !== d.address))   // a nameless one is called by its address
    property var about: null      // the device you clicked last, and what is up with it:
    property bool trying: false
    property string problem: ""
    readonly property var icons: ({ "audio-headphones": "headphones", "audio-headset": "headset_mic", "audio-card": "speaker", "input-keyboard": "keyboard", "input-mouse": "mouse",
                                    "input-gaming": "sports_esports", "phone": "mobile", "computer": "computer", "video-display": "tv" })

    function click(d) {
        about = d; problem = ""; trying = d.paired && !d.connected
        if (d.paired) d.connected = !d.connected
        else if (!d.pairing) d.pair()
    }
    Connections {
        target: page.about
        function onPairedChanged() { if (target.paired) { page.problem = ""; page.trying = true; target.trusted = true; target.connected = true } }   // you paired it to use it, also next time
        function onPairingChanged() { if (!target.pairing && !target.paired) page.problem = "Pairing did not work. If it shows a code, pair it in the Bluetooth manager." }
        function onStateChanged() {
            if (target.state === BluetoothDeviceState.Connecting) return
            if (page.trying && !target.connected) page.problem = "Could not connect. Is it on and close by?"
            page.trying = false
        }
    }
    Component.onDestruction: if (searching) adapter.discovering = false

    Component {
        id: line
        ColumnLayout {
            id: entry
            required property var modelData
            readonly property var dev: modelData
            spacing: 4
            onHeightChanged: if (page.about === dev) page.reveal(entry)
            Line {
                icon: page.icons[entry.dev.icon] ?? "bluetooth"
                name: entry.dev.name; on: entry.dev.connected
                note: entry.dev.pairing ? "Pairing…" : entry.dev.state === BluetoothDeviceState.Connecting ? "Connecting…"
                    : entry.dev.connected ? "Connected" + (entry.dev.batteryAvailable ? ", " + Math.round(entry.dev.battery * 100) + "%" : "") : entry.dev.paired ? "" : "New"
                onClicked: page.click(entry.dev)
            }
            T { visible: page.about === entry.dev && text !== ""; text: page.problem; wrapMode: Text.WordWrap; Layout.leftMargin: 46; Layout.bottomMargin: 6; Layout.fillWidth: true }
        }
    }

    T {
        visible: !page.on
        text: page.adapter ? "Turn Bluetooth on to use your devices." : "No Bluetooth adapter found."
        color: Theme.muted
    }
    ColumnLayout { visible: page.yours.length > 0; spacing: 2; Repeater { model: ScriptModel { values: page.yours } delegate: line } }
    // Found ones go below this line, so it stays under your pointer instead of a stranger's phone.
    Line { visible: page.on; icon: "bluetooth_searching"; on: page.searching; name: page.searching ? "Stop searching" : "Search for devices"; note: page.searching ? "Searching…" : ""
        onClicked: page.adapter.discovering = !page.searching }
    ColumnLayout { visible: page.found.length > 0; spacing: 2; Repeater { model: ScriptModel { values: page.found } delegate: line } }
    Line { icon: "tune"; name: "Bluetooth manager"; end: "open_in_new"; onClicked: page.island.run(["blueman-manager"]) }
}
