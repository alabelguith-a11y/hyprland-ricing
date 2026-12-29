import QtQuick
import QtQuick.Layouts

// One scrollable page of the settings window: a title and a column of controls.
Flickable {
    id: page

    property string title
    default property alias content: col.data

    clip: true
    contentWidth: width
    contentHeight: col.implicitHeight
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: page.width
        spacing: 12

        Lbl {
            text: page.title
            font.pixelSize: 20
            font.bold: true
            color: Theme.accent
            Layout.bottomMargin: 4
        }
    }
}
