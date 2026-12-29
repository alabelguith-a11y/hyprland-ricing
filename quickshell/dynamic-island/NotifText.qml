import QtQuick
import QtQuick.Layouts

// Who, what, and up to two lines of the message.
ColumnLayout {
    property var n
    spacing: 2
    RowLayout {
        spacing: 10
        T { text: n?.summary ?? ""; font.pixelSize: 14; font.weight: Font.DemiBold; Layout.fillWidth: true }
        T { text: n?.appName ?? ""; color: Theme.muted; font.pixelSize: 12; Layout.maximumWidth: 120 }
    }
    T {
        visible: text !== ""
        text: n?.body ?? ""; color: Theme.muted
        wrapMode: Text.Wrap; maximumLineCount: 2; lineHeight: 1.1; Layout.fillWidth: true
    }
}
