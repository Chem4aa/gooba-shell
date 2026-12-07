import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    spacing: 10
    readonly property var snapshot: Store.usage
    function percent(n) { return typeof n === "number" ? (Store.slimeTheme ? Math.round(n) + "%" : n.toFixed(1) + "%") : "Unavailable"; }
    function bytes(n) { return typeof n === "number" ? (n / 1073741824).toFixed(1) + " GB" : "—"; }
    Component.onCompleted: Store.send({op: "usage"})
    Timer { interval: 1000; running: Store.expanded && Store.panel === "usage"; repeat: true; onTriggered: Store.send({op: "usage"}) }

    RowLayout {
        Layout.fillWidth: true
        IsleText { text: Store.slimeTheme ? "Live telemetry · 60s" : "Last 60 seconds · updates every second"; color: Store.muted; Layout.fillWidth: true; font.pixelSize: 11; wrapMode: Text.WordWrap }
        IsleButton { iconName: "tasks"; text: "Processes"; showText: true; subtle: Store.slimeTheme; onClicked: Store.open("tasks") }
    }

    ScrollView {
        id: usageScroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: usageScroll.availableWidth
            spacing: Store.slimeTheme ? 10 : 12

            Repeater {
                model: [
                    {
                        title: "CPU",
                        icon: "cpu",
                        metric: "cpu",
                        value: root.snapshot.cpu,
                        shortDetail: (root.snapshot.cores || []).length + " cores",
                        detail: (root.snapshot.cores || []).length + " logical cores"
                    },
                    {
                        title: "RAM",
                        icon: "memory",
                        metric: "memory",
                        value: root.snapshot.memory,
                        shortDetail: root.bytes(root.snapshot.memoryUsed) + " / " + root.bytes(root.snapshot.memoryTotal),
                        detail: root.bytes(root.snapshot.memoryUsed) + " used / " + root.bytes(root.snapshot.memoryTotal) + " total · " + root.bytes(root.snapshot.memoryAvailable) + " available"
                    }
                ].concat((root.snapshot.gpuDetails || []).map(g => ({
                    title: Store.slimeTheme ? "GPU" : g.name,
                    icon: "gpu",
                    gpu: g.id,
                    value: g.usage,
                    shortDetail: g.temperature === null || g.temperature === undefined ? root.bytes(g.vramUsed) : g.temperature + "°C · " + root.bytes(g.vramUsed),
                    detail: "VRAM " + root.bytes(g.vramUsed) + " / " + (g.vramTotal > 0 ? root.bytes(g.vramTotal) : "—") + (g.temperature === null ? "" : " · " + g.temperature + " °C")
                })))
                delegate: Tile {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: Store.slimeTheme ? 104 : (modelData.metric === "cpu" ? 190 : 174)

                    // ---- SLIME LAYOUT: Clean 2-column split matching mockup (Left stats, Right glowing spline / liquid wave) ----
                    RowLayout {
                        visible: Store.slimeTheme
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.topMargin: 12
                        anchors.bottomMargin: 12
                        spacing: 14

                        ColumnLayout {
                            Layout.fillWidth: false
                            Layout.preferredWidth: 128
                            Layout.minimumWidth: 120
                            Layout.maximumWidth: 136
                            Layout.fillHeight: true
                            spacing: 2
                            RowLayout {
                                spacing: 6
                                IsleIcon { name: modelData.icon; Layout.preferredWidth: 15; Layout.preferredHeight: 15; color: Store.accent }
                                IsleText { text: modelData.title; font.pixelSize: 12; font.bold: true; color: Store.muted; elide: Text.ElideRight }
                            }
                            IsleText { text: root.percent(modelData.value); font.pixelSize: 28; font.bold: true; color: Store.ink }
                            IsleText { text: modelData.shortDetail; font.pixelSize: 11; color: Store.muted; Layout.maximumWidth: 128; elide: Text.ElideRight }
                        }

                        UsageGraph {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 140
                            Layout.fillHeight: true
                            samples: root.snapshot.history || []
                            metric: modelData.metric || ""
                            gpu: modelData.gpu || ""
                            liquidWave: modelData.metric === "memory"
                            currentValue: typeof modelData.value === "number" ? modelData.value : -1
                        }
                    }

                    // ---- LEGACY LAYOUT ----
                    ColumnLayout {
                        visible: !Store.slimeTheme
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            IsleIcon { name: modelData.icon; Layout.preferredWidth: 24; Layout.preferredHeight: 24; color: Store.accent }
                            IsleText { text: modelData.title; Layout.fillWidth: true; font.bold: true; elide: Text.ElideRight }
                            IsleText { text: root.percent(modelData.value); color: Store.accent; font.pixelSize: 19 }
                        }
                        IsleText { text: modelData.detail; Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 11; color: Store.muted }
                        UsageGraph { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 55; samples: root.snapshot.history || []; metric: modelData.metric || ""; gpu: modelData.gpu || "" }
                        RowLayout { Layout.fillWidth: true; IsleText { text: "−60 s"; font.pixelSize: 10; color: Store.muted } Item { Layout.fillWidth: true } IsleText { text: "Now · 0–100%"; font.pixelSize: 10; color: Store.muted } }
                    }
                }
            }

            Tile {
                Layout.fillWidth: true
                implicitHeight: coreFlow.implicitHeight + 50
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 14; spacing: 8
                    IsleText { text: "CPU cores"; font.bold: true; font.pixelSize: 12; color: Store.slimeTheme ? Store.muted : Store.ink }
                    Flow {
                        id: coreFlow
                        Layout.fillWidth: true
                        spacing: 7
                        Repeater {
                            model: root.snapshot.cores || []
                            delegate: Rectangle {
                                required property var modelData
                                width: 76; height: 36; radius: Store.slimeTheme ? 11 : 9
                                color: Qt.alpha(Store.colors.background, Store.slimeTheme ? 0.65 : 1)
                                border.width: 1
                                border.color: Store.slimeTheme ? Qt.alpha(Store.accent, 0.24) : Store.colors.border
                                Rectangle { anchors.left: parent.left; anchors.bottom: parent.bottom; height: 3; radius: 2; width: parent.width * (modelData.usage || 0) / 100; color: Store.accent }
                                IsleText { anchors.centerIn: parent; font.pixelSize: 10; text: modelData.name.replace("cpu", "#") + " · " + (modelData.usage === null ? "—" : Math.round(modelData.usage) + "%") }
                            }
                        }
                    }
                }
            }

            IsleText { Layout.fillWidth: true; text: "Swap: " + root.bytes(root.snapshot.swapUsed) + " / " + root.bytes(root.snapshot.swapTotal) + " · RAM excludes reclaimable memory."; wrapMode: Text.WordWrap; color: Store.muted; font.pixelSize: 11 }
            IsleText { Layout.fillWidth: true; visible: !(root.snapshot.gpuDetails || []).length; text: "GPU telemetry is not exposed by this driver."; color: Store.muted }
        }
    }
}
