import Quickshell
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts

// Wi-Fi: a click joins a network, leaves it, or asks for its password. The password goes to NetworkManager over D-Bus, not on a command line.
SubPage {
    id: page
    title: "Wi-Fi"
    switchable: true; on: Networking.wifiEnabled
    onSwitched: Networking.wifiEnabled = !Networking.wifiEnabled

    readonly property WifiDevice dev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var nets: !on || !dev ? [] : dev.networks.values.filter(n => n.name)
        .sort((a, b) => b.connected - a.connected || saved(b) - saved(a) || bars(b) - bars(a) || a.name.localeCompare(b.name))   // by bars: a trembling signal must not shuffle the lines
    property var about: null      // the network you clicked last, and what is up with it:
    property bool asking: false
    property bool joining: false
    property bool fresh: false     // it was not saved before the last try
    property string problem: ""

    function bars(n) { return Math.max(1, Math.min(4, Math.ceil(n.signalStrength * 4))) }
    function open(n) { return [WifiSecurityType.Open, WifiSecurityType.Owe].includes(n.security) }
    function byPassword(n) { return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(n.security) }
    function saved(n) { return n.known && !(fresh && n === about) }   // one that is only being tried keeps its place in the list
    function say(n, asks, joins, words) {
        fresh = joins ? !n.known : fresh && n === about   // worked out anew for every try: failed() forgets what is fresh
        about = n; asking = asks; joining = joins; problem = words
    }

    function click(n) {
        if (n.connected) { say(n, false, false, ""); n.disconnect() }
        else if (n.known || open(n)) { say(n, false, true, ""); n.connect() }
        else if (byPassword(n)) say(n, !(asking && about === n), false, "")
        else island.run(["nm-connection-editor"])   // company and university networks need more than a password
    }
    function join(n, password) {
        if (password.length < 8 && n.security !== WifiSecurityType.Sae) { problem = "Wi-Fi passwords have at least 8 characters."; return }
        say(n, false, true, "")
        n.connectWithPsk(password)
    }
    // A saved password can be wrong too, so every failure may ask for it again.
    function failed(reason) {
        if (!joining) return   // an old failure can be repeated when a connection ends for another reason
        if (fresh) about.forget()   // NetworkManager saves a network before it knows whether the password is right
        const near = reason !== ConnectionFailReason.WifiNetworkLost
        say(about, near && byPassword(about), false, reason === ConnectionFailReason.NoSecrets ? "That password did not work." : near ? "Could not connect." : "Out of reach. Move closer and try again.")
    }

    Connections {
        target: page.about
        function onConnectionFailed(reason) { page.failed(reason) }
        function onConnectedChanged() { if (target.connected) page.joining = page.fresh = false }
    }
    Component.onCompleted: if (dev) dev.scannerEnabled = true
    onDevChanged: if (dev) dev.scannerEnabled = true
    Component.onDestruction: if (dev) dev.scannerEnabled = false
    Timer { interval: 8000; running: page.joining && page.about?.stateChanging === false; onTriggered: page.failed(ConnectionFailReason.Unknown) }   // NetworkManager said no without a word

    T {
        visible: page.nets.length === 0
        text: !page.dev ? "No Wi-Fi adapter found." : page.on ? "Looking for networks…" : "Turn Wi-Fi on to see the networks around you."
        color: Theme.muted; wrapMode: Text.WordWrap; Layout.fillWidth: true
    }
    ColumnLayout {
        spacing: 2
        Repeater {
            model: ScriptModel { values: page.nets }
            ColumnLayout {
                id: entry   // not "item": inside a Loader that is the Loader's own
                required property var modelData
                readonly property var net: modelData
                readonly property bool mine: page.about === net
                spacing: 4
                onHeightChanged: if (mine) page.reveal(entry)
                Line {
                    icon: ["network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][page.bars(entry.net) - 1]
                    name: entry.net.name; on: entry.net.connected
                    note: entry.net.connected ? "Connected" : entry.net.state === ConnectionState.Connecting || (entry.mine && page.joining) ? "Connecting…" : page.saved(entry.net) ? "Saved" : ""
                    end: page.open(entry.net) ? "" : "lock"
                    onClicked: page.click(entry.net)
                }
                T { visible: entry.mine && text !== ""; text: page.problem; Layout.leftMargin: 46; Layout.fillWidth: true }
                Loader {
                    active: entry.mine && page.asking; visible: active
                    Layout.fillWidth: true; Layout.leftMargin: 46; Layout.bottomMargin: 6
                    sourceComponent: RowLayout {
                        spacing: 8
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 32; radius: 16; color: "transparent"; border.width: 2; border.color: Theme.accent
                            TextInput {
                                id: word
                                anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                                verticalAlignment: TextInput.AlignVCenter; clip: true; echoMode: TextInput.Password
                                color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.bg; font { family: Theme.font; pixelSize: 13 }
                                Component.onCompleted: forceActiveFocus()
                                onAccepted: page.join(entry.net, text)
                                Keys.onEscapePressed: page.asking = false
                                Keys.onLeftPressed: e => e.accepted = cursorPosition === 0        // at its ends the arrows
                                Keys.onRightPressed: e => e.accepted = cursorPosition === length   // must not leave for another tab
                                T { visible: word.text === ""; height: parent.height; text: "Password"; color: Theme.muted }
                            }
                        }
                        Btn { text: "Connect"; solid: true; onClicked: page.join(entry.net, word.text) }
                    }
                }
            }
        }
    }
    Line { icon: "tune"; name: "Connection editor"; end: "open_in_new"; onClicked: page.island.run(["nm-connection-editor"]) }
}
