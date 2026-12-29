import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

// Output / microphone volume, output device picker and a mixer button.
// Used by the bar's volume popup and the settings window.
ColumnLayout {
    id: panel

    signal done()   // asks the host to close (after launching the mixer)

    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null

    Layout.fillWidth: true
    spacing: 6

    component LevelRow: RowLayout {
        id: lr
        property var node: null      // PwNodeAudio
        property string icon
        property string mutedIcon

        Layout.fillWidth: true
        Lbl {
            text: lr.node && lr.node.muted ? lr.mutedIcon : lr.icon
            color: lr.node && lr.node.muted ? Theme.muted : Theme.accent
            Layout.preferredWidth: 20
            MouseArea { anchors.fill: parent; onClicked: if (lr.node) lr.node.muted = !lr.node.muted }
        }
        VolumeSlider {
            Layout.fillWidth: true
            value: lr.node ? lr.node.volume : 0
            dimmed: lr.node ? lr.node.muted : true
            onMoved: v => { if (lr.node) { lr.node.volume = v; lr.node.muted = false; } }
        }
        Lbl {
            text: (lr.node ? Math.round(lr.node.volume * 100) : 0) + "%"
            color: Theme.muted
            Layout.preferredWidth: 38
            horizontalAlignment: Text.AlignRight
        }
    }

    LevelRow { node: panel.audio; icon: ""; mutedIcon: "" }
    LevelRow { node: panel.mic; icon: ""; mutedIcon: ""; visible: panel.mic !== null }

    Lbl { text: "Output"; color: Theme.muted; font.pixelSize: 11 }
    Repeater {
        model: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
        delegate: Rectangle {
            id: sinkRow
            required property var modelData
            readonly property bool current: Pipewire.defaultAudioSink === modelData
            Layout.fillWidth: true
            implicitHeight: 30
            radius: 6
            color: sinkMouse.containsMouse ? Theme.hover : "transparent"
            Lbl {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                elide: Text.ElideRight
                text: (sinkRow.current ? "  " : "     ")
                      + (sinkRow.modelData.description || sinkRow.modelData.name)
                color: sinkRow.current ? Theme.accent : Theme.text
            }
            MouseArea {
                id: sinkMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: Pipewire.preferredDefaultAudioSink = sinkRow.modelData
            }
        }
    }

    Btn { text: "Mixer"; onClicked: { panel.done(); Quickshell.execDetached(Theme.mixerCmd); } }
}
