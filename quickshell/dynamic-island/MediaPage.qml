import QtQuick
import QtQuick.Layouts

// What is playing, and the volume.
Stage {
    id: page
    required property var island
    readonly property var player: island.player
    implicitHeight: col.implicitHeight

    function time(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }

    Timer { interval: 1000; repeat: true; running: page.shown && (page.player?.isPlaying ?? false); onTriggered: page.player.positionChanged() }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 16

        ColumnLayout {
            visible: !page.player
            Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 12; Layout.bottomMargin: 8
            spacing: 4
            T { text: "Nothing playing"; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
            T { text: "Play something in any app and its controls show up here."; color: Theme.muted }
        }
        RowLayout {
            visible: !!page.player
            spacing: 18
            Art { Layout.preferredWidth: 112; Layout.preferredHeight: 112; radius: 16; source: page.player?.trackArtUrl ?? "" }
            ColumnLayout {
                spacing: 2
                T { text: page.player?.trackTitle || "Unknown title"; font.pixelSize: 19; font.weight: Font.DemiBold; Layout.fillWidth: true }
                T { text: page.player?.trackArtist ?? ""; color: Theme.muted; font.pixelSize: 14; Layout.fillWidth: true }
                Item { Layout.fillHeight: true }
                RowLayout {
                    spacing: 18
                    IconBtn { text: "skip_previous"; filled: true; font.pixelSize: 28; rest: Theme.fg; onClicked: page.player.previous() }
                    Rectangle {
                        implicitWidth: 48; implicitHeight: 48; radius: 24; color: Theme.fg
                        IconBtn { anchors.fill: parent; text: page.player?.isPlaying ? "pause" : "play_arrow"; filled: true; font.pixelSize: 28; color: Theme.bg; onClicked: page.player.togglePlaying() }
                    }
                    IconBtn { text: "skip_next"; filled: true; font.pixelSize: 28; rest: Theme.fg; onClicked: page.player.next() }
                    Item { Layout.fillWidth: true }
                    T { text: page.player?.identity ?? ""; color: Theme.muted; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom }
                }
            }
        }
        ColumnLayout {
            visible: (page.player?.length ?? 0) > 0
            spacing: 0
            Wave {
                Layout.fillWidth: true
                value: (page.player?.position ?? 0) / Math.max(1, page.player?.length ?? 1)
                playing: page.shown && (page.player?.isPlaying ?? false)
                seekable: page.player?.canSeek ?? false
                onMoved: v => page.player.position = page.player.length * v
            }
            RowLayout {
                T { text: page.time(page.player?.position ?? 0); color: Theme.muted; font.pixelSize: 12; tabular: true }
                Item { Layout.fillWidth: true }
                T { text: page.time(page.player?.length ?? 0); color: Theme.muted; font.pixelSize: 12; tabular: true }
            }
        }
        Level {
            Layout.fillWidth: true
            value: page.island.vol; off: icon === "volume_off"; icon: page.island.volIcon
            onMoved: v => page.island.setVol(v)
            onIconClicked: page.island.mute()
        }
    }
}
