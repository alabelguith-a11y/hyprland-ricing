import QtQuick

// Clickable icon.
Icon {
    id: b
    signal clicked()
    property color rest: Theme.muted
    color: ma.containsMouse ? Theme.fg : rest
    scale: ma.pressed ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: 100 } }
    MouseArea { id: ma; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
}
