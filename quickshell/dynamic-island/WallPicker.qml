import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts

// The wallpapers of the current theme, over the whole screen: the picker of the bar. shell.qml builds it when you open it.
PanelWindow {
    id: win
    signal done()
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "#d9000000"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "dynamic-island-wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function apply(path) { Theme.setWallpaper(path); done() }
    function step(by) { list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + by)) }

    MouseArea {
        anchors.fill: parent
        focus: true
        onClicked: win.done()
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) win.done()
            else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) win.step(-1)
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) win.step(1)
            else if (e.key === Qt.Key_Home) win.step(-list.count)
            else if (e.key === Qt.Key_End) win.step(list.count)
            else if ([Qt.Key_Return, Qt.Key_Enter].includes(e.key) && list.currentItem) win.apply(list.currentItem.filePath)
            else if (e.key === Qt.Key_R && list.count > 1) win.apply(Theme.walls.other())
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width
            spacing: 22

            T { Layout.alignment: Qt.AlignHCenter; text: Theme.current + " wallpapers"; color: Theme.accent; font.pixelSize: 22; font.weight: Font.Bold }
            ListView {
                id: list
                Layout.fillWidth: true
                implicitHeight: 200
                orientation: ListView.Horizontal; spacing: 24; cacheBuffer: 2000
                model: Theme.walls
                highlightRangeMode: ListView.StrictlyEnforceRange; highlightMoveDuration: 250
                preferredHighlightBegin: width / 2 - 160; preferredHighlightEnd: width / 2 + 160
                Component.onCompleted: currentIndex = Math.max(0, Theme.walls.indexOf(Theme.url(Theme.wallpaper)))
                WheelHandler {
                    property real turned: 0   // a touchpad sends many small turns, a wheel 120 per notch
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => { turned += e.angleDelta.y || e.angleDelta.x; const n = Math.trunc(turned / 120); turned -= n * 120; win.step(-n) }
                }
                delegate: Item {
                    id: card
                    required property int index
                    required property string fileName
                    required property string filePath
                    readonly property bool here: ListView.isCurrentItem
                    width: 320; height: list.height
                    ClippingRectangle {
                        anchors.centerIn: parent
                        width: card.here ? 320 : 250; height: card.here ? 200 : 156; radius: 12
                        color: Theme.surface; opacity: card.here ? 1 : 0.65
                        border.width: card.here ? 3 : 1; border.color: card.here ? Theme.accent : "#33ffffff"
                        Behavior on width { NumberAnimation { duration: 150 } }
                        Behavior on height { NumberAnimation { duration: 150 } }
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        Image { anchors.fill: parent; source: Theme.url(card.filePath); sourceSize: Qt.size(640, 400); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        Icon { visible: Theme.wallpaper === card.filePath; anchors { top: parent.top; right: parent.right; margins: 8 } text: "check"; color: Theme.accent }   // the one you have now
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (card.here) win.apply(card.filePath); else list.currentIndex = card.index }
                }
            }
            T { Layout.alignment: Qt.AlignHCenter; text: list.currentItem?.fileName ?? "Add wallpapers to ~/Pictures/Wallpapers/" + Theme.current; font.pixelSize: 16 }
            T { Layout.alignment: Qt.AlignHCenter; text: "← →  or scroll   ·   Enter / click  apply   ·   R  random   ·   Esc  close"; color: Theme.muted; font.pixelSize: 12 }
        }
    }
}
