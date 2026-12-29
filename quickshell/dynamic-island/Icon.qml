import QtQuick

// Material Symbols glyph, by name ("music_note").
Text {
    property bool filled: false
    color: Theme.fg
    font.family: Theme.iconFont
    font.pixelSize: 20
    font.variableAxes: ({ "FILL": filled ? 1 : 0, "wght": 500, "opsz": 24 })   // don't animate these: every step is one more font kept in memory
    renderType: Text.NativeRendering   // the default renderer punches holes where this font's outlines overlap
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
