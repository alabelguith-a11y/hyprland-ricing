import QtQuick
import QtQuick.Layouts

// One line of the settings: a round islet that is lit while the thing is on, its name, what it is doing now, and where a click leads.
Rectangle {
    id: line
    property string icon
    property string name
    property string note
    property string end            // the icon at the end, or "switch"
    property bool on: false
    property bool flips: false     // the islet is a switch of its own
    property bool fixed: false     // there is nothing to choose, it only tells
    signal clicked()
    signal flipped()

    Layout.fillWidth: true; Layout.leftMargin: -8; Layout.rightMargin: -8   // the hover color reaches a little past the text
    implicitHeight: 46; radius: 14
    color: area.containsMouse ? Theme.surface : "transparent"

    MouseArea { id: area; visible: !line.fixed; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: line.clicked() }
    RowLayout {
        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
        spacing: 12
        Rectangle {
            implicitWidth: 34; implicitHeight: 34; radius: 17
            color: line.on ? Theme.accent : Qt.alpha(Theme.fg, 0.08)
            scale: islet.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: 100 } }
            Icon { anchors.fill: parent; text: line.icon; filled: true; color: line.on ? Theme.bg : Theme.fg }
            MouseArea { id: islet; enabled: line.flips; anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: line.flipped() }
        }
        T { text: line.name; font.pixelSize: 14; Layout.fillWidth: true }
        T { visible: text !== ""; text: line.note; color: Theme.muted; tabular: true; Layout.maximumWidth: 220 }
        Icon { visible: text !== "" && text !== "switch"; opacity: line.fixed ? 0 : 1; text: line.end; color: Theme.muted; font.pixelSize: 18 }
        Toggle { visible: line.end === "switch"; on: line.on; onClicked: line.clicked() }
    }
}
