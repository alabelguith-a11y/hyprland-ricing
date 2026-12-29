import QtQuick
import QtQuick.Layouts

// Every theme as the desktop you would get, then the wallpapers of the current one.
Stage {
    implicitHeight: content.implicitHeight
    onShownChanged: if (shown) content.active = true   // built on the first visit: nine folders and their images are not needed at login

    Loader { id: content; active: false; width: parent.width; sourceComponent: ColumnLayout {
        spacing: 14

        GridLayout {
            columns: 3; columnSpacing: 12; rowSpacing: 8
            Repeater {
                model: Theme.names
                Item {
                    id: tile
                    required property string modelData
                    readonly property bool here: Theme.current === modelData
                    Layout.fillWidth: true
                    implicitHeight: 98
                    Walls { id: folder; dir: Theme.dirOf(tile.modelData); pick: Theme.pickOf(tile.modelData) }
                    Rectangle {   // the current one gets a shoreline
                        anchors { fill: mini; margins: -4 }
                        radius: 14; color: "transparent"; border.width: 2; border.color: tile.here ? Theme.accent : "transparent"
                    }
                    Mini {
                        id: mini
                        width: parent.width; height: 74
                        preset: Theme.presets[tile.modelData]
                        wall: folder.current
                        scale: area.pressed ? 0.97 : 1
                        Behavior on scale { NumberAnimation { duration: 100 } }
                    }
                    T { anchors { top: mini.bottom; topMargin: 7; horizontalCenter: parent.horizontalCenter }
                        text: tile.modelData; font.pixelSize: 12; font.weight: tile.here ? Font.DemiBold : Font.Medium
                        color: tile.here ? Theme.accent : area.containsMouse ? Theme.fg : Theme.muted }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Theme.set(tile.modelData) }
                }
            }
        }
        T {
            visible: Theme.walls.count === 0
            text: "Add wallpapers to ~/Pictures/Wallpapers/" + Theme.current
            color: Theme.muted; Layout.fillWidth: true
        }
        RowLayout {
        visible: Theme.walls.count > 0
        spacing: 12
        ListView {
            id: strip
            Layout.fillWidth: true
            implicitHeight: 60
            orientation: ListView.Horizontal; spacing: 8; clip: true
            model: Theme.walls
            highlightMoveDuration: 180
            function shuffle() { Theme.setWallpaper(Theme.walls.other()); currentIndex = Theme.walls.indexOf(Theme.url(Theme.wallpaper)) }   // and scrolls to it
            NumberAnimation { id: slide; target: strip; property: "contentX"; duration: 180; easing.type: Easing.OutCubic }
            WheelHandler {   // the wheel, or two fingers up and down, scrolls the strip sideways
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => {
                    const from = slide.running ? slide.to : strip.contentX   // quick steps add up
                    slide.to = Math.max(0, Math.min(strip.contentWidth - strip.width, from - (e.angleDelta.y || e.angleDelta.x)))
                    slide.restart()
                }
            }
            delegate: Item {
                id: thumb
                required property string filePath
                readonly property bool here: Theme.wallpaper === filePath
                width: 100; height: 60
                Art { anchors.fill: parent; anchors.margins: thumb.here ? 4 : 0; radius: 8; source: Theme.url(thumb.filePath)
                    Behavior on anchors.margins { NumberAnimation { duration: 120 } } }
                Rectangle { anchors.fill: parent; radius: 12; color: "transparent"; border.width: 2; border.color: thumb.here ? Theme.accent : "transparent" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Theme.setWallpaper(thumb.filePath) }
            }
        }
        IconBtn { visible: Theme.walls.count > 1; text: "shuffle"; onClicked: strip.shuffle() }
        }
    } }
}
