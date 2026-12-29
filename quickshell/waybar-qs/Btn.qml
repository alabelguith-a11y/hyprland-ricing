import QtQuick
import QtQuick.Layouts

// Outlined text button for popups and the settings window. `active` fills it with the accent.
Rectangle {
    id: b

    property string text
    property bool active: false
    signal clicked()

    Layout.fillWidth: true
    Layout.preferredWidth: 1   // buttons in a row share it evenly; set implicitWidth for a content-sized one
    implicitWidth: label.implicitWidth + 24
    implicitHeight: 30
    radius: 6
    color: active ? Theme.accent : mouse.containsMouse ? Theme.hover : "transparent"
    border.color: Theme.border

    Lbl {
        id: label
        anchors.centerIn: parent
        text: b.text
        color: b.active ? "#131313" : Theme.text
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
}
