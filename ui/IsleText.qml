import QtQuick
Text {
    color: Store.ink
    font.family: Store.config.appearance.font
    font.pixelSize: Store.config.appearance.fontSize
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
