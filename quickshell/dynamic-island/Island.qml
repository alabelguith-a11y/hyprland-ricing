import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

// The island. It is always exactly as big as what it shows: idle, gauge (volume/brightness/charge), notif (popup), the open panel, or what a keybind opened.
// The land keeps still; the water around it moves: an arriving notification sends out a ripple.
PanelWindow {
    id: win

    property bool expanded: false
    property string mode: "idle"
    property int tab: 0       // 0 to 3 as in the header, 4 is the calendar
    property string sub: ""   // the settings page behind the overview, by its name in SettingsPage.parts
    property string menu: ""  // what a keybind opened in place of the tabs: "power" or "clipboard"
    property var notif: null
    property bool ready: false
    property real level: -1   // 0..1 while the gauge shows the brightness or the battery, -1 when it shows the volume
    property string levelIcon
    readonly property var message: mode === "notif" ? notif : Notifs.urgent ?? notif   // the last one stays while it fades out

    // Read here and not in the settings, so apps find a tray from the start. Wi-Fi and Bluetooth have their own lines.
    readonly property var apps: SystemTray.items.values.filter(i => !/nm-applet|network|blueman|bluetooth/i.test(i.id + " " + i.title))
    property var app: null    // the one whose menu is open
    function nameOf(app) { return app?.tooltipTitle || app?.title || app?.id || "" }

    readonly property var players: Mpris.players.values
    readonly property MprisPlayer player: players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property string volIcon: muted || vol === 0 ? "volume_off" : vol < 0.5 ? "volume_down" : "volume_up"
    readonly property date now: clock.date
    readonly property UPowerDevice bat: UPower.displayDevice
    readonly property real ram: 1 - kib("MemAvailable") / kib("MemTotal")   // the share in use, counted as `free` and the bar do
    function kib(name) { return Number(meminfo.text().match(name + ": +(\\d+)")[1]) }

    anchors.top: true
    implicitWidth: 640
    implicitHeight: 632
    exclusiveZone: 44
    color: "transparent"
    WlrLayershell.namespace: "dynamic-island"
    readonly property bool raised: expanded || Displays.left > 0 || !!Notifs.urgent   // then above full-screen windows too: its keys act, and a question nobody sees would undo what you chose
    WlrLayershell.layer: raised ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // Hyprland hides the closed island behind a full-screen window, but no longer once it was raised above one
    readonly property bool covered: !raised && Hyprland.toplevels.values.some(t => t.wayland?.fullscreen && t.workspace?.active && t.monitor?.name === screen.name)
    contentItem.opacity: covered ? 0 : 1
    mask: Region { item: win.covered ? null : pill }

    function flash(m, ms) {
        if (expanded) return
        mode = m
        revert.interval = ms
        revert.restart()
    }
    function measure(value, icon, ms) { level = value; levelIcon = icon; flash("gauge", ms) }
    function setVol(v) { if (sink?.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)) } }

    function mute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted }
    function run(cmd) { expanded = false; Quickshell.execDetached(cmd) }
    function openPage(name) { menu = ""; expanded = true; tab = name === "appearance" ? 2 : 3; sub = name in settings.parts ? name : "" }
    function step(by) {   // the arrow keys
        if (menu) return
        if (tab === 4) calendar.away += by; else tab = (tab + 4 + by) % 4
    }
    function toggle(name) {   // for the keybinds: "power" or "clipboard". The same key again closes it
        if (expanded && menu === name) { expanded = false; return }
        menu = name
        expanded = true
    }

    onExpandedChanged: {
        if (expanded) { mode = "idle"; sub = ""; pill.forceActiveFocus() }
        else menu = ""
    }
    onRaisedChanged: if (!raised) frames = 0
    onTabChanged: if (tab === 3) sub = ""

    PwObjectTracker { objects: [win.sink] }
    SystemClock { id: clock; precision: panel.visible ? SystemClock.Seconds : SystemClock.Minutes }
    Timer { interval: 1500; running: true; onTriggered: win.ready = true } // ignore the volume burst on startup
    Timer { id: revert; onTriggered: win.mode = "idle" }
    FileView { id: meminfo; path: "/proc/meminfo"; blockLoading: true }
    Timer { interval: 2000; running: idle.shown && !win.covered; repeat: true; triggeredOnStart: true; onTriggered: meminfo.reload() }   // only while you can see the number

    Connections {
        target: win.sink?.audio ?? null; enabled: win.ready
        function onVolumeChanged() { win.measure(-1, "", 1600) }
        function onMutedChanged() { win.measure(-1, "", 1600) }
    }
    Connections {
        target: Notifs
        function onArrived(n) { win.notif = n; win.flash("notif", 5000); if (!Theme.calm) ripple.restart() }
        function onBrightness(v) { win.measure(v, "light_mode", 1600) }
    }
    Connections {
        target: UPower; enabled: win.ready && UPower.displayDevice.isLaptopBattery
        function onOnBatteryChanged() { if (!UPower.onBattery) win.measure(UPower.displayDevice.percentage, "battery_charging_full", 3000) }   // longer: you come from the cable
    }
    Connections { target: win.notif; function onClosed() { if (win.mode === "notif") win.mode = "idle" } }   // read elsewhere, say on your phone
    HyprlandFocusGrab { windows: [win]; active: win.expanded && win.seen; onCleared: win.expanded = false }

    // Hyprland also stops drawing a surface it has hidden. Opened then, the island would take keys unseen, and P is "Shut down".
    // So it takes keys only once it has been drawn. If that does not happen, it moves to a new surface, which is always drawn.
    property int frames: 0   // drawn since it was raised
    readonly property bool seen: raised && frames > 2
    Connections { target: pill.Window.window; enabled: win.raised && !win.seen; function onFrameSwapped() { win.frames++ } }
    Timer { interval: 150; running: win.raised && !win.seen; onTriggered: { win.visible = false; win.visible = true } }

    // ---------- water ----------
    RectangularShadow {
        anchors.fill: pill; radius: pill.radius
        blur: win.expanded ? 44 : 18; offset.y: win.expanded ? 12 : 4; color: Qt.rgba(0, 0, 0, 0.42)
        Behavior on blur { NumberAnimation { duration: 300 } }
    }
    ParallelAnimation {
        id: ripple
        SequentialAnimation { PauseAnimation { duration: 220 } NumberAnimation { target: ring1; property: "t"; from: 0; to: 1; duration: 1300; easing.type: Easing.OutCubic } }
        SequentialAnimation { PauseAnimation { duration: 480 } NumberAnimation { target: ring2; property: "t"; from: 0; to: 1; duration: 1300; easing.type: Easing.OutCubic } }
    }
    component Ring: Rectangle {
        property real t: 1   // 0 at the shore, 1 gone
        anchors.centerIn: pill
        width: pill.width + t * 88; height: pill.height + t * 88; radius: pill.radius + t * 44
        visible: t < 1; opacity: 1 - t
        color: "transparent"; border.width: 2; border.color: Theme.accent
    }
    Ring { id: ring1 }
    Ring { id: ring2 }

    // ---------- land ----------
    FocusScope {
        id: pill
        readonly property Stage stage: Displays.left > 0 ? ask : win.expanded ? ({ power: power, clipboard: clipboard })[win.menu] ?? panel : win.mode === "gauge" ? gauge : win.mode === "notif" || Notifs.urgent ? popup : idle
        readonly property real radius: Math.min(height / 2, 30)

        anchors.horizontalCenter: parent.horizontalCenter
        y: 4
        width: stage.implicitWidth
        height: stage.implicitHeight
        clip: true
        Behavior on width { SpringAnimation { spring: 4; damping: 0.36; epsilon: 0.2 } }
        Behavior on height { SpringAnimation { spring: 4; damping: 0.36; epsilon: 0.2 } }

        Rectangle {
            anchors.fill: parent; radius: pill.radius
            color: Theme.bg; border.color: Qt.alpha(Theme.fg, 0.09)
        }
        // on the pill itself, so they still work after a text field inside it had the focus
        Keys.onEscapePressed: if (!win.menu && win.tab === 3 && win.sub) win.sub = ""; else win.expanded = false
        Keys.onLeftPressed: win.step(-1)
        Keys.onRightPressed: win.step(1)

        MouseArea {
            id: hover
            anchors.fill: parent
            enabled: !win.expanded && pill.stage !== ask; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            function atClock(x) { const at = mapToItem(when, x, 0).x; return pill.stage === idle && at > -6 && at < when.width + 6 }
            onClicked: e => {
                if (e.button === Qt.MiddleButton) { win.player?.togglePlaying(); return }
                win.tab = pill.stage === popup ? 1 : atClock(e.x) ? 4 : 3
                win.expanded = true
            }
            onWheel: e => win.setVol(win.vol + (e.angleDelta.y > 0 ? 0.05 : -0.05))
        }

        // ---------- idle ----------
        Stage {
            id: idle
            shown: pill.stage === this
            implicitWidth: row.implicitWidth + (hover.containsMouse ? 42 : 32); implicitHeight: 36
            RowLayout {
                id: row
                anchors.centerIn: parent
                spacing: 12
                Row {   // workspaces: you are on the island, the others are dots
                    spacing: 5
                    Repeater {
                        model: ScriptModel { values: Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === win.screen.name) }
                        Rectangle {
                            required property var modelData
                            readonly property bool here: modelData.active
                            anchors.verticalCenter: parent.verticalCenter
                            width: here ? Math.max(24, num.implicitWidth + 14) : 6; height: here ? 18 : 6; radius: height / 2
                            color: here ? Theme.tint : Qt.alpha(Theme.muted, 0.6)
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            T { id: num; anchors.centerIn: parent; text: modelData.id; opacity: here ? 1 : 0; color: Theme.accent; font.pixelSize: 12; font.weight: Font.DemiBold; tabular: true }
                        }
                    }
                }
                RowLayout {   // lights up under the pointer, since a click here opens the calendar and not the settings
                    id: when
                    readonly property bool aimed: hover.containsMouse && hover.atClock(hover.mouseX)
                    spacing: 12
                    T { text: Qt.formatDateTime(win.now, "HH:mm"); font.pixelSize: 14; font.weight: Font.DemiBold; tabular: true; color: when.aimed ? Theme.accent : Theme.fg }
                    T { visible: !track.visible; text: Qt.formatDateTime(win.now, "ddd d MMM"); color: when.aimed ? Theme.accent : Theme.muted }
                }
                RowLayout {
                    id: track
                    visible: win.player?.isPlaying ?? false
                    spacing: 8
                    Art { Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 6; source: win.player?.trackArtUrl ?? "" }
                    T { text: win.player?.trackTitle ?? ""; color: Theme.muted; Layout.maximumWidth: 200 }
                }
                RowLayout {   // RAM in use, and the battery if there is one
                    spacing: 4
                    Icon { text: "memory_alt"; filled: true; color: Theme.muted; font.pixelSize: 16 }
                    T { text: Math.round(win.ram * 100) + "%"; color: Theme.muted; tabular: true }
                    Icon {
                        visible: win.bat.isLaptopBattery; Layout.leftMargin: 6
                        text: win.bat.state === UPowerDeviceState.Charging ? "battery_charging_full" : win.bat.percentage > 0.92 ? "battery_full" : "battery_" + Math.round(win.bat.percentage * 7) + "_bar"
                        filled: true; color: Theme.muted; font.pixelSize: 16
                    }
                    T { visible: win.bat.isLaptopBattery; text: Math.round(win.bat.percentage * 100) + "%"; color: Theme.muted; tabular: true }
                }
            }
        }

        // ---------- volume / brightness / charge ----------
        Stage {
            id: gauge
            shown: pill.stage === this
            implicitWidth: 260; implicitHeight: 36
            Level {
                anchors.fill: parent; color: "transparent"; enabled: false
                value: win.level >= 0 ? win.level : win.vol
                off: win.level < 0 && win.volIcon === "volume_off"
                icon: win.level >= 0 ? win.levelIcon : win.volIcon
            }
        }

        // ---------- notification popup ----------
        Stage {
            id: popup
            shown: pill.stage === this
            implicitWidth: 400; implicitHeight: Math.max(60, words.implicitHeight + 28)
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 20 }
                spacing: 12
                NotifIcon { n: win.message; Layout.preferredWidth: 40; Layout.preferredHeight: 40; radius: 12 }
                NotifText { id: words; n: win.message; Layout.fillWidth: true }
                IconBtn { visible: win.message?.urgency === NotificationUrgency.Critical; text: "close"; onClicked: win.message.dismiss() }   // the others leave by themselves
            }
        }

        // ---------- a changed display waits for your yes ----------
        Stage {
            id: ask
            shown: pill.stage === this
            implicitWidth: 420; implicitHeight: 52
            RowLayout {
                anchors { fill: parent; leftMargin: 20; rightMargin: 10 }
                spacing: 8
                T { text: Displays.tuned ? "Keep this setting?" : "Keep this layout?"; font.pixelSize: 14; font.weight: Font.DemiBold }
                T { text: "Goes back in " + Displays.left + " s"; color: Theme.muted; tabular: true; Layout.fillWidth: true }
                Btn { text: "Undo"; onClicked: Displays.undo() }
                Btn { text: "Keep"; solid: true; onClicked: Displays.keep() }
            }
        }

        // ---------- what a keybind opens in place of the tabs ----------
        PowerMenu { id: power; island: win; shown: pill.stage === this }
        Clipboard { id: clipboard; island: win; shown: pill.stage === this }

        // ---------- open panel ----------
        Stage {
            id: panel
            shown: pill.stage === this
            implicitWidth: 480; implicitHeight: head.height + pages.height + 52

            RowLayout {
                id: head
                x: 16; y: 16; width: parent.width - 32
                spacing: 2
                Repeater {
                    model: [["music_note", "Media"], ["notifications", "Notifications"], ["palette", "Themes"], ["settings", "Settings"]]
                    Rectangle {
                        id: t
                        required property var modelData
                        required property int index
                        readonly property bool here: win.tab === index
                        implicitWidth: here ? name.x + name.implicitWidth + 14 : 36; implicitHeight: 32; radius: 16; clip: true
                        color: here ? Theme.tint : ma.containsMouse ? Theme.surface : "transparent"
                        Behavior on implicitWidth { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Repeater {   // the outline gives way to the solid icon
                            model: [false, true]
                            Icon { required property bool modelData
                                x: 8; width: 20; height: parent.height; text: t.index === 1 && Notifs.dnd ? "notifications_off" : t.modelData[0]; filled: modelData; color: t.here ? Theme.accent : Theme.muted
                                opacity: t.here === modelData ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
                        }
                        T { id: name; x: 34; height: parent.height; text: t.modelData[1]; color: Theme.accent; font.weight: Font.DemiBold; opacity: t.here ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } } }
                        Rectangle { visible: t.index === 1 && !t.here && Notifs.list.length > 0; x: 21; y: 7; width: 7; height: 7; radius: 3.5; color: Theme.accent }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.tab = t.index; win.sub = "" } }
                    }
                }
                Item { Layout.fillWidth: true }
                Rectangle {   // the clock is the tab of the calendar
                    readonly property bool here: win.tab === 4
                    implicitWidth: clockRow.implicitWidth + 20; implicitHeight: 32; radius: 16
                    color: here ? Theme.tint : clockArea.containsMouse ? Theme.surface : "transparent"
                    RowLayout {
                        id: clockRow
                        anchors.centerIn: parent
                        spacing: 8
                        T { text: Qt.formatDateTime(win.now, "ddd d MMM"); color: win.tab === 4 ? Theme.accent : Theme.muted }
                        T { text: Qt.formatDateTime(win.now, "HH:mm:ss"); color: win.tab === 4 ? Theme.accent : Theme.fg; font.weight: Font.DemiBold; tabular: true }
                    }
                    MouseArea { id: clockArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.tab = 4 }
                }
                IconBtn { text: "keyboard_arrow_up"; font.pixelSize: 22; Layout.leftMargin: 2; Layout.rightMargin: 2; onClicked: win.expanded = false }
            }
            Item {
                id: pages
                x: 20; y: head.y + head.height + 16; width: parent.width - 40
                height: [media, notifs, themes, settings, calendar][win.tab].implicitHeight
                MediaPage    { id: media;    island: win; shown: panel.shown && win.tab === 0; width: pages.width }
                NotifsPage   { id: notifs;   shown: panel.shown && win.tab === 1; width: pages.width }
                ThemesPage   { id: themes;   shown: panel.shown && win.tab === 2; width: pages.width }
                SettingsPage { id: settings; island: win; shown: panel.shown && win.tab === 3; width: pages.width }
                CalendarPage { id: calendar; shown: panel.shown && win.tab === 4; width: pages.width }
            }
        }
    }
}
