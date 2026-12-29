import QtQuick

// A level that rises like a tide: at zero it is a round islet holding the icon, at full it covers the whole track.
Rectangle {
    id: root
    property real value: 0
    property bool off: false
    property string label: Math.round(value * 100) + "%"
    property string icon
    property color water: Theme.accent
    signal moved(real v)
    signal iconClicked()

    implicitHeight: 36
    radius: height / 2
    color: Theme.surface

    Rectangle {
        id: tide
        width: root.height + (root.width - root.height) * Math.max(0, Math.min(1, root.value))
        height: parent.height
        radius: root.radius
        color: root.off ? Theme.muted : root.water
        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
    Icon { width: root.height; height: root.height; text: root.icon; filled: true; color: Theme.bg }
    T {
        id: words
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        text: root.label
        tabular: true; font.weight: Font.DemiBold
        color: tide.width > x + width / 2 ? Theme.bg : Theme.fg
    }
    MouseArea {
        anchors.fill: parent; anchors.leftMargin: root.height; preventStealing: true   // not even by a page that scrolls
        cursorShape: Qt.PointingHandCursor
        function go(x) { root.moved(Math.max(0, Math.min(1, x / width))) }
        onPressed: e => go(e.x)
        onPositionChanged: e => go(e.x)
    }
    MouseArea { width: root.height; height: root.height; cursorShape: Qt.PointingHandCursor; onClicked: root.iconClicked() }
}
