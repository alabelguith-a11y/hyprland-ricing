import QtQuick

// The island's text. Always plain: titles, network and device names come from strangers and must not turn into HTML.
Text {
    property bool tabular: false   // equal-width digits, for clocks and percentages
    color: Theme.fg
    font.family: Theme.font
    font.pixelSize: 13
    font.weight: Font.Medium
    font.features: tabular ? { "tnum": 1 } : {}
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
