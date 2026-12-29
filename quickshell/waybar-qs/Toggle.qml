import QtQuick

// On/off switch. Emits toggled(); the parent flips the real state.
Rectangle {
    id: t

    property bool checked: false
    signal toggled()

    implicitWidth: 40
    implicitHeight: 20
    radius: 10
    color: checked ? Theme.accent : Theme.muted

    Rectangle {
        width: 16; height: 16; radius: 8; y: 2
        x: t.checked ? 22 : 2
        color: "#131313"
        Behavior on x { NumberAnimation { duration: 120 } }
    }
    MouseArea { anchors.fill: parent; onClicked: t.toggled() }
}
