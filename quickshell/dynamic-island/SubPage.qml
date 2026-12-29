import QtQuick
import QtQuick.Layouts

// A page behind the settings overview: the way back, its name, maybe a switch, then its content, which scrolls when it is long.
ColumnLayout {
    id: page
    required property var island
    property string title
    property bool switchable: false
    property bool on: false
    signal switched()
    default property alias content: col.data
    spacing: 12

    // scrolls to what a click opened under a line at the lower edge
    function reveal(item) { glide.to = item.mapToItem(col, 0, item.height).y - list.height; if (glide.to > list.contentY) glide.restart() }
    NumberAnimation { id: glide; target: list; property: "contentY"; duration: 160; easing.type: Easing.OutCubic }

    RowLayout {
        Rectangle {
            Layout.leftMargin: -8
            implicitWidth: name.x + name.implicitWidth + 14; implicitHeight: 32; radius: 16
            color: back.containsMouse ? Theme.surface : "transparent"
            Icon { x: 5; height: parent.height; text: "chevron_left"; font.pixelSize: 24; color: Theme.muted }
            T { id: name; x: 32; height: parent.height; text: page.title; font.pixelSize: 16; font.weight: Font.DemiBold }
            MouseArea { id: back; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.island.sub = "" }
        }
        Item { Layout.fillWidth: true }
        Toggle { visible: page.switchable; on: page.on; onClicked: page.switched() }
    }
    Flickable {
        id: list
        Layout.fillWidth: true; Layout.leftMargin: -8; Layout.rightMargin: -8
        implicitHeight: Math.min(contentHeight, 440)
        contentHeight: col.implicitHeight; interactive: contentHeight > height
        clip: true; boundsBehavior: Flickable.StopAtBounds
        ColumnLayout { id: col; x: 8; width: parent.width - 16; spacing: 8 }
    }
}
