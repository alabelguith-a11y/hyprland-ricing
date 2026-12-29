import QtQuick

// One of many: the capsule is on the one you have.
Rectangle {
    id: chip
    property string text
    property bool here: false
    signal clicked()

    implicitHeight: 26; radius: 13
    color: here ? Theme.tint : ma.containsMouse ? Theme.surface : "transparent"
    T { anchors.centerIn: parent; text: chip.text; tabular: true; color: chip.here ? Theme.accent : Theme.muted; font.weight: chip.here ? Font.DemiBold : Font.Medium }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
}
