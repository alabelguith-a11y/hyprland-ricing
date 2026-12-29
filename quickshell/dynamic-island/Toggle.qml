import QtQuick

// On/off. The same tide as Level: off is a round islet, on covers the track.
Rectangle {
    id: root
    property bool on: false
    signal clicked()

    implicitWidth: 44; implicitHeight: 26; radius: 13
    color: Qt.alpha(Theme.fg, 0.14)
    Rectangle { width: knob.x + 23; height: 26; radius: 13; color: Theme.accent; opacity: root.on ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 160 } } }
    Rectangle {
        id: knob
        x: root.on ? 21 : 3; y: 3; width: 20; height: 20; radius: 10
        color: root.on ? Theme.bg : Theme.muted
        Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
