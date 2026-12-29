import QtQuick
import QtQuick.Effects

// One layer of the island. Layers cross-fade through a short blur, so the pill seems to refocus instead of swapping text.
// They stay centered, so the content holds still while the pill opens or closes around it.
Item {
    id: root
    property bool shown: false
    anchors.horizontalCenter: parent.horizontalCenter
    opacity: 0
    visible: opacity > 0
    enabled: shown
    scale: 0.94 + 0.06 * opacity
    layer.enabled: visible && opacity < 1
    layer.effect: MultiEffect { blurEnabled: true; blurMax: 24; blur: 1 - root.opacity }

    states: State { name: "shown"; when: root.shown; PropertyChanges { root.opacity: 1 } }
    transitions: [
        Transition { to: "shown"; NumberAnimation { property: "opacity"; duration: 220; easing.type: Easing.InOutQuad } },
        Transition { NumberAnimation { property: "opacity"; duration: 110; easing.type: Easing.OutQuad } }   // gone before the shrinking pill cuts into it
    ]
}
