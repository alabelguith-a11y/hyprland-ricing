import QtQuick

// Text button. The solid one is the answer you most likely want.
Rectangle {
    id: b
    property string text
    property bool solid: false
    signal clicked()

    implicitWidth: label.implicitWidth + 28; implicitHeight: 32; radius: 16
    color: solid ? Theme.accent : Qt.alpha(Theme.fg, ma.containsMouse ? 0.14 : 0.08)
    scale: ma.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: 100 } }
    T { id: label; anchors.centerIn: parent; text: b.text; color: b.solid ? Theme.bg : Theme.fg; font.weight: Font.DemiBold }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
