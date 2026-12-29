import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// What you copied before: type to search, Enter puts it back on the clipboard. cliphist keeps the list, shell.qml has it fed.
Stage {
    id: page
    required property var island
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/island-clipboard"   // its pictures, only while you look at them
    implicitWidth: 480; implicitHeight: content.height + 32

    Loader {
        id: content
        active: page.shown || page.visible   // read anew each time it opens
        x: 16; y: 16; width: page.width - 32
        sourceComponent: ColumnLayout {
            id: col
            property var all: null   // lines of "id<tab>text", newest first; null until they are read
            spacing: 10

            function key(line) { return line.split("\t", 1)[0] }
            function show() { const q = search.text.toLowerCase(); rows.values = (all ?? []).filter(l => l.slice(l.indexOf("\t")).toLowerCase().includes(q)) }
            function copy(line) { page.island.run(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", key(line)]) }
            function forget(line) { Quickshell.execDetached(["sh", "-c", 'echo "$1" | cliphist delete', "sh", key(line)]); all = all.filter(l => l !== line); show() }
            function clear() { Quickshell.execDetached(["cliphist", "wipe"]); all = []; show() }

            Process { running: true; command: ["cliphist", "list"]; stdout: StdioCollector { onStreamFinished: { col.all = text.split("\n").filter(l => l); col.show(); list.currentIndex = 0 } } }
            Component.onDestruction: Quickshell.execDetached(["rm", "-rf", page.dir])

            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36; radius: 18; color: Theme.surface
                    Icon { width: 36; height: 36; text: "search"; color: Theme.muted }
                    TextInput {
                        id: search
                        anchors { fill: parent; leftMargin: 36; rightMargin: 14 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.fg; selectionColor: Theme.accent; selectedTextColor: Theme.bg; font { family: Theme.font; pixelSize: 14 }
                        Component.onCompleted: forceActiveFocus()
                        onTextChanged: { col.show(); list.currentIndex = 0 }
                        onAccepted: if (list.currentItem) col.copy(list.currentItem.modelData)
                        Keys.onUpPressed: list.decrementCurrentIndex()
                        Keys.onDownPressed: list.incrementCurrentIndex()
                        Keys.onDeletePressed: if (list.currentItem) col.forget(list.currentItem.modelData)
                        T { visible: search.text === ""; height: parent.height; text: "Search what you copied"; font.pixelSize: 14; color: Theme.muted }
                    }
                }
                Btn { visible: list.count > 0 && search.text === ""; text: "Clear all"; onClicked: col.clear() }   // not next to search results: it clears more than those
            }
            T {
                visible: col.all !== null && list.count === 0
                text: col.all?.length ? "Nothing you copied matches." : "Nothing copied yet."
                color: Theme.muted; Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 6; Layout.bottomMargin: 6
            }
            ListView {
                id: list
                visible: count > 0
                Layout.fillWidth: true
                implicitHeight: Math.min(340, contentHeight)   // cuts the ninth row in half, so you see there is more
                clip: true; spacing: 2; boundsBehavior: Flickable.StopAtBounds; highlightMoveDuration: 120
                model: ScriptModel { id: rows }
                delegate: Rectangle {
                    id: row
                    required property string modelData
                    readonly property var image: /^\d+\t\[\[ binary data (.+) (\S+) (\d+)x(\d+) \]\]$/.exec(modelData)   // size, format, width, height
                    readonly property string file: page.dir + "/" + col.key(modelData)
                    readonly property bool here: ListView.isCurrentItem
                    width: list.width; height: image ? 60 : 38; radius: 14
                    color: here ? Theme.tint : area.containsMouse || cross.containsMouse ? Theme.surface : "transparent"
                    Process {
                        running: !!row.image
                        command: ["sh", "-c", 'mkdir -p "$1" && cliphist decode "$2" > "$3.part" && mv "$3.part" "$3"', "sh", page.dir, col.key(row.modelData), row.file]
                        onExited: code => { if (code === 0) art.source = "file://" + row.file }
                    }
                    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: col.copy(row.modelData) }
                    RowLayout {
                        anchors { fill: parent; leftMargin: row.image ? 8 : 12; rightMargin: 12 }
                        spacing: 12
                        Art { id: art; visible: !!row.image; icon: "image"; radius: 8; Layout.preferredWidth: 78; Layout.preferredHeight: 44 }
                        T { text: row.image ? row.image[3] + " × " + row.image[4] : row.modelData.slice(row.modelData.indexOf("\t") + 1); Layout.fillWidth: true }
                        T { visible: !!row.image; text: row.image ? row.image[2].toUpperCase() + ", " + row.image[1] : ""; color: row.here ? Theme.fg : Theme.muted }
                        Icon {
                            text: "close"; font.pixelSize: 18; color: cross.containsMouse ? Theme.fg : Theme.muted
                            opacity: row.here || area.containsMouse || cross.containsMouse ? 1 : 0
                            MouseArea { id: cross; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: col.forget(row.modelData) }
                        }
                    }
                }
            }
        }
    }
}
