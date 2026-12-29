import QtQuick

// One of a few: the capsule sits on the one you have.
Rectangle {
    id: root
    property var model: []        // [key, label] each
    property string current
    signal picked(string key)
    readonly property int at: model.findIndex(m => m[0] === current)
    readonly property real part: width / Math.max(1, model.length)

    implicitHeight: 36; radius: 18
    color: Theme.surface
    Rectangle {
        visible: root.at >= 0
        x: root.at * root.part; width: root.part; height: parent.height; radius: 18; color: Theme.tint
        Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    }
    Row {
        Repeater {
            model: root.model
            T {
                required property var modelData
                required property int index
                width: root.part; height: root.height; leftPadding: 3; rightPadding: 3; horizontalAlignment: Text.AlignHCenter
                text: modelData[1]
                color: index === root.at ? Theme.accent : ma.containsMouse ? Theme.fg : Theme.muted
                font.weight: index === root.at ? Font.DemiBold : Font.Medium
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(modelData[0]) }
            }
        }
    }
}
