import QtQuick
Rectangle {
    radius: Store.config.appearance.cardRadius
    color: Qt.alpha(Store.colors.card, .82)
    border.width: Store.config.appearance.border ? 1 : 0
    border.color: Store.colors.border
}
