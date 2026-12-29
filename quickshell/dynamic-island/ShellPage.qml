import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// Which shell runs.
SubPage {
    id: page
    title: "Shell"
    readonly property string home: Quickshell.env("HOME")
    readonly property string choice: shellChoice.text().trim() || "waybar-qs"

    FileView { id: shellChoice; path: page.home + "/.local/state/qs-active-shell"; watchChanges: true; onFileChanged: reload(); printErrors: false }

    RowLayout {
        spacing: 14; Layout.topMargin: 4; Layout.bottomMargin: 4
        Repeater {
            model: [["dynamic-island", "Dynamic Island"], ["waybar-qs", "Bar"]]
            Item {
                id: shell
                required property var modelData
                readonly property bool here: page.choice === modelData[0]
                readonly property bool island: modelData[0] === "dynamic-island"
                Layout.fillWidth: true
                implicitHeight: 146
                Rectangle {
                    anchors { fill: mini; margins: -4 }
                    radius: 16; color: "transparent"; border.width: 2; border.color: shell.here ? Theme.accent : "transparent"
                }
                Mini {
                    id: mini
                    width: parent.width; height: 118; radius: 12
                    preset: Theme.p; bar: !shell.island
                    wall: Theme.wallpaper
                }
                T { anchors { top: mini.bottom; topMargin: 9; horizontalCenter: parent.horizontalCenter }
                    text: shell.modelData[1]; font.weight: shell.here ? Font.DemiBold : Font.Medium
                    color: shell.here ? Theme.accent : area.containsMouse ? Theme.fg : Theme.muted }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached([page.home + "/.config/quickshell/shell-switch.sh", shell.modelData[0]]) }
            }
        }
    }
    T {
        text: "Your theme and its wallpaper stay in both. Your choice also starts at login."
        color: Theme.muted; wrapMode: Text.WordWrap; lineHeight: 1.15; Layout.fillWidth: true
    }
}
