import QtQuick
import QtQuick.Layouts

// A month at a time, with today in the capsule. Left and Right turn the page.
Stage {
    id: page
    property int away: 0             // months from this one
    property date today: new Date()
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + away, 1)
    readonly property int lead: (month.getDay() + 6) % 7   // days of the month before in the first row: the week starts on Monday
    implicitHeight: col.implicitHeight
    onShownChanged: if (shown) { today = new Date(); away = 0 }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 10
        RowLayout {
            spacing: 6
            T { text: Qt.formatDate(page.month, "MMMM yyyy"); font.pixelSize: 16; font.weight: Font.DemiBold; Layout.fillWidth: true }
            Btn { visible: page.away !== 0; text: "Today"; implicitHeight: 28; onClicked: page.away = 0 }
            IconBtn { text: "chevron_left"; font.pixelSize: 24; onClicked: page.away-- }
            IconBtn { text: "chevron_right"; font.pixelSize: 24; onClicked: page.away++ }
        }
        Grid {
            columns: 7
            Repeater {
                model: 7
                T { required property int index; width: page.width / 7; height: 24; horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(new Date(2024, 0, 1 + index), "ddd"); font.pixelSize: 12; color: Theme.muted }   // 1 January 2024 was a Monday
            }
            Repeater {
                model: 42   // always six weeks, so the panel keeps still while you turn pages
                Item {
                    id: cell
                    required property int index
                    readonly property date day: new Date(page.month.getFullYear(), page.month.getMonth(), 1 - page.lead + index)
                    readonly property bool here: day.toDateString() === page.today.toDateString()
                    width: page.width / 7; height: 36
                    Rectangle { anchors.centerIn: parent; width: 44; height: 30; radius: 15; color: cell.here ? Theme.tint : "transparent" }
                    T {
                        anchors.centerIn: parent; text: cell.day.getDate(); font.pixelSize: 14; tabular: true
                        color: cell.here ? Theme.accent : cell.day.getMonth() === page.month.getMonth() ? Theme.fg : Qt.alpha(Theme.muted, 0.5)
                        font.weight: cell.here ? Font.DemiBold : Font.Medium
                    }
                }
            }
        }
    }
}
