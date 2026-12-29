import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

// Volume, microphone, and where the sound comes out.
SubPage {
    id: page
    title: "Sound"
    readonly property PwNode mic: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [page.mic] }

    Level {
        Layout.fillWidth: true
        value: page.island.vol; off: page.island.volIcon === "volume_off"; icon: page.island.volIcon
        onMoved: v => page.island.setVol(v)
        onIconClicked: page.island.mute()
    }
    Level {
        visible: !!page.mic?.audio
        Layout.fillWidth: true
        value: page.mic?.audio?.volume ?? 0; off: page.mic?.audio?.muted ?? false; icon: off ? "mic_off" : "mic"
        onMoved: v => { page.mic.audio.muted = false; page.mic.audio.volume = v }
        onIconClicked: page.mic.audio.muted = !page.mic.audio.muted
    }
    ColumnLayout {
        spacing: 2; Layout.topMargin: 4
        Repeater {
            model: ScriptModel { values: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream) }
            Line {
                required property var modelData
                icon: /head|ear|bluez/i.test(modelData.name + modelData.description) ? "headphones" : /hdmi|displayport/i.test(modelData.name) ? "tv" : "speaker"
                name: modelData.description || modelData.name
                on: page.island.sink === modelData; note: on ? "In use" : ""
                onClicked: Pipewire.preferredDefaultAudioSink = modelData
            }
        }
    }
    Line { icon: "tune"; name: "Volume mixer"; end: "open_in_new"; onClicked: page.island.run(["pavucontrol"]) }
}
