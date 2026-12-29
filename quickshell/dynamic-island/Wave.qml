import QtQuick

// A song's timeline as water: waves up to the playhead while it plays, flat calm when paused.
Item {
    id: root
    property real value: 0      // 0..1
    property bool playing: false
    property bool seekable: true
    property real swell: playing ? 1 : 0
    readonly property real head: (width - 4) * Math.max(0, Math.min(1, value))   // left edge of the playhead
    signal moved(real v)

    implicitHeight: 24
    Behavior on swell { NumberAnimation { duration: 600; easing.type: Easing.InOutSine } }

    component Line: Rectangle { anchors.verticalCenter: parent.verticalCenter; height: 4; radius: 2 }

    Line { x: root.head + 9; width: root.width - x; visible: width > 0; color: Theme.surface }                       // still to come
    Line { width: root.head - 5; visible: width > 0; opacity: 1 - root.swell; color: Theme.accent }                  // played, calm
    Item {                                                                                                           // played, waving
        width: Math.max(0, root.head - 1); height: parent.height; clip: true
        visible: root.swell > 0; opacity: root.swell
        transform: Scale { origin.y: root.height / 2; yScale: root.swell }
        Canvas {   // drawn once, then only moved, at 25 steps a second: repainting it every frame took half a CPU core
            id: water
            readonly property real period: 40
            width: root.width + period; height: parent.height
            Timer { interval: 40; repeat: true; running: root.playing && root.visible && !Theme.calm; onTriggered: water.x = (water.x - 0.6) % water.period }
            onWidthChanged: requestPaint()   // or the first, narrow drawing gets stretched
            Connections { target: Theme; function onAccentChanged() { water.requestPaint() } }
            onPaint: {
                const c = getContext("2d")
                c.reset(); c.lineWidth = 4; c.lineJoin = "round"; c.strokeStyle = Theme.accent; c.beginPath()
                for (let x = -2; x <= width + 2; x += 2) c.lineTo(x, height / 2 + 3 * Math.sin(2 * Math.PI * x / period))
                c.stroke()
            }
        }
        Rectangle {   // the waves rise out of the shore instead of being cut off
            width: 10; height: parent.height
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.bg } GradientStop { position: 1; color: Qt.alpha(Theme.bg, 0) } }
        }
    }
    Line { x: root.head; width: 4; height: 16; color: Theme.fg }                                                     // the playhead
    MouseArea {
        anchors.fill: parent; enabled: root.seekable; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: e => root.moved(e.x / width)
    }
}
