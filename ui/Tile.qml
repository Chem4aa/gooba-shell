import QtQuick

Rectangle {
    id: tile
    property bool glowing: false
    readonly property bool glass: Store.slimeTheme && Store.glassEffect
    radius: Store.slimeTheme ? Math.max(18, Store.config.appearance.cardRadius) : Store.config.appearance.cardRadius
    color: Qt.alpha(Store.colors.card, glass ? Math.max(0.24, Store.surfaceAlpha * 0.78) : Math.max(0.30, Store.surfaceAlpha * 0.90))
    border.width: Store.config.appearance.border ? 1 : 0
    border.color: glass
        ? Qt.alpha(Store.accent, tile.glowing ? 0.68 : 0.28)
        : (tile.glowing ? Store.accent : Store.colors.border)
    Behavior on border.color { ColorAnimation { duration: Store.motion ? 130 : 0 } }

    // Subtle soft outer luminous halo (Glass panel effect enabled)
    Rectangle {
        visible: tile.glass && Store.config.appearance.border
        anchors.fill: parent
        anchors.margins: -2
        radius: parent.radius + 2
        color: "transparent"
        border.width: 2
        border.color: Qt.alpha(Store.accent, tile.glowing ? 0.22 : 0.08)
        z: -1
    }

    // Subtle top-edge inner glass highlight (Glass panel effect enabled)
    Rectangle {
        visible: tile.glass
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
