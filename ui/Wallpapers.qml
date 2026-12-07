import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    property string monitor: "*"
    property string selectedPath: ""
    property string filterKind: "all"
    readonly property var filteredLibrary: Store.wallpaperLibrary.filter(row => {
        if (filterKind === "live") return !!row.video;
        if (filterKind === "static") return !row.video;
        return true;
    })
    readonly property var selection: Store.wallpaperLibrary.find(row => row.path === selectedPath) || null
    readonly property bool inlineSlime: Store.slimeTheme && !Store.wallpaperOpen
    spacing: inlineSlime ? 12 : 14

    // Header row (hidden when embedded cleanly inside Slime Island since SlimeNavRail is above)
    RowLayout {
        visible: !root.inlineSlime
        IsleIcon { name: "wallpaper"; color: Store.accent; Layout.preferredWidth: 28; Layout.preferredHeight: 28 }
        IsleText { text: "Wallpapers"; font.pixelSize: 25; Layout.fillWidth: true }
        IsleButton { iconName: "close"; hint: "Close"; onClicked: Store.wallpaperOpen = false }
    }

    // Minimal Slime filter + monitor + folder bar
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            visible: Store.slimeTheme
            spacing: 4
            Repeater {
                model: [{id: "all", label: "All"}, {id: "live", label: "Live"}, {id: "static", label: "Static"}]
                delegate: IsleButton {
                    required property var modelData
                    text: modelData.label
                    showText: true
                    implicitHeight: 30
                    selected: root.filterKind === modelData.id
                    subtle: root.filterKind !== modelData.id
                    onClicked: root.filterKind = modelData.id
                }
            }
        }
        Field {
            id: folder
            Layout.fillWidth: true
            text: Store.config.wallpaper.folder
            placeholderText: "Wallpaper folder"
            onAccepted: refresh.clicked()
        }
        IsleButton {
            id: refresh
            iconName: Store.slimeTheme ? "folder" : ""
            text: Store.slimeTheme ? "" : "Open folder"
            showText: !Store.slimeTheme
            hint: "Load wallpaper folder"
            onClicked: { Store.set("wallpaper.folder", folder.text); Store.send({op: "wallpaper-library"}); }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 16

        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: width / Math.max(1, Math.floor(width / 184))
            cellHeight: 146
            model: root.filteredLibrary
            delegate: Tile {
                required property var modelData
                width: grid.cellWidth - 10
                height: grid.cellHeight - 10
                border.color: root.selectedPath === modelData.path ? Store.accent : (Store.slimeTheme ? Qt.alpha(Store.accent, 0.22) : Store.colors.border)
                border.width: root.selectedPath === modelData.path ? 2 : 1
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 5
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: modelData.preview
                            fillMode: Store.slimeTheme ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Rectangle {
                            visible: !!modelData.video
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 5
                            width: 22; height: 18; radius: 9
                            color: Qt.alpha(Store.colors.background, 0.82)
                            border.width: 1; border.color: Qt.alpha(Store.accent, 0.5)
                            IsleText { anchors.centerIn: parent; text: "▶"; font.pixelSize: 9; color: Store.accent }
                        }
                    }
                    IsleText { text: (Store.slimeTheme || !modelData.video ? "" : "▶  ") + modelData.name; Layout.fillWidth: true; font.pixelSize: 11; elide: Text.ElideRight }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectedPath = modelData.path
                    onDoubleClicked: if (!modelData.error) apply.clicked()
                }
            }
            IsleText { anchors.centerIn: parent; visible: grid.count === 0; text: Store.wallpaperLoading ? "Loading previews…" : "No wallpapers in this folder"; color: Store.muted }
        }

        ColumnLayout {
            Layout.preferredWidth: root.inlineSlime ? 260 : 300
            Layout.maximumWidth: 340
            Layout.fillHeight: true
            spacing: 10
            Tile {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                Image { anchors.fill: parent; anchors.margins: 8; source: root.selection ? root.selection.preview : ""; fillMode: Image.PreserveAspectFit; asynchronous: true }
                IsleText { anchors.centerIn: parent; visible: !root.selection; text: "Select a wallpaper"; color: Store.muted }
            }
            IsleText { text: root.selection ? root.selection.name : ""; wrapMode: Text.WordWrap; Layout.fillWidth: true; font.bold: true }
            IsleText { text: root.selection && root.selection.video ? "Live video wallpaper" : "Static image wallpaper"; visible: !!root.selection; font.pixelSize: 11; color: Store.muted }

            // Active wallpaper palette preview dots (shows live dynamic theme colors)
            RowLayout {
                visible: Store.slimeTheme
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [Store.colors.background, Store.colors.card, Store.accent, Store.ink]
                    delegate: Rectangle {
                        required property color modelData
                        width: 18; height: 18; radius: 9
                        color: modelData
                        border.width: 1; border.color: Qt.alpha(Store.accent, 0.45)
                    }
                }
                Item { Layout.fillWidth: true }
                IsleText { text: Store.config.appearance.source === "wallpaper" ? "Auto palette" : "Manual"; font.pixelSize: 10; color: Store.muted }
            }

            IsleCombo {
                Layout.fillWidth: true
                model: ["All monitors"].concat(Store.state.monitors.map(m => m.name))
                onActivated: root.monitor = currentIndex === 0 ? "*" : model[currentIndex]
                palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                IsleButton {
                    id: apply
                    Layout.fillWidth: true
                    selected: true
                    text: root.monitor === "*" ? "Apply" : "Apply to " + root.monitor
                    enabled: !!root.selection && !root.selection.error && Store.state.monitors.length > 0
                    onClicked: Store.changeWallpaper({op: "wallpaper", monitor: root.monitor, value: root.selectedPath})
                }
                IsleButton {
                    iconName: Store.slimeTheme ? "trash" : ""
                    text: Store.slimeTheme ? "" : "Remove"
                    showText: !Store.slimeTheme
                    hint: "Remove current wallpaper"
                    onClicked: Store.changeWallpaper({op: "wallpaper-remove", value: root.monitor})
                }
            }
        }
    }

    IsleText {
        visible: !root.inlineSlime || !!Store.wallpaperLibraryError || (root.selection && !!root.selection.error) || Store.wallpaperLoading || (Store.wallpaperApplied === root.selectedPath && !!root.selectedPath)
        text: Store.wallpaperLibraryError || (root.selection ? root.selection.error : "") || (Store.wallpaperApplied === root.selectedPath && root.selectedPath ? "Wallpaper applied" : Store.wallpaperLoading ? "Generating cached previews…" : "Select an image or video. Previews are cached between visits.")
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: 11
        color: Store.accent
    }
    IsleText { visible: Store.message !== ""; text: Store.message; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Store.muted }
}
