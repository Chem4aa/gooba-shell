import QtQuick

Rectangle {
    id: tile
    property bool glowing: false
    radius: Store.slimeTheme ? Math.max(18, Store.config.appearance.cardRadius) : Store.config.appearance.cardRadius
    color: Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.72 : 0.82)
    border.width: Store.config.appearance.border ? 1 : 0
    border.color: Store.slimeTheme
        ? Qt.alpha(Store.accent, tile.glowing ? 0.68 : 0.28)
        : Store.colors.border
    Behavior on border.color { ColorAnimation { duration: Store.motion ? 130 : 0 } }

    // Subtle soft outer luminous halo (Slime theme)
    Rectangle {
        visible: Store.slimeTheme && Store.config.appearance.border
        anchors.fill: parent
        anchors.margins: -2
        radius: parent.radius + 2
        color: "transparent"
        border.width: 2
        border.color: Qt.alpha(Store.accent, tile.glowing ? 0.22 : 0.08)
        z: -1
    }

    // Subtle top-edge inner glass highlight (Slime theme)
    Rectangle {
        visible: Store.slimeTheme
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, parent.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Store.accent, tile.glowing ? 0.14 : 0.07) }
            GradientStop { position: 0.35; color: "transparent" }
        }
        z: -1
    }
}
