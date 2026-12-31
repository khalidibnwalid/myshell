import "../config/"
import QtQuick

// Text with the shell's font and default colour. Plain by default: titles of windows, notifications and files
// come from other programs, and as rich text they could load pictures from the internet.
Text {
    textFormat: Text.PlainText
    color: Appearance.fgColor
    font.family: Appearance.fontFamily
    font.pixelSize: 14
}
