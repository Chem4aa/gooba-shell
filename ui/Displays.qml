import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ScrollView {
    id: root
    clip: true; contentWidth: availableWidth
    property var rows: []
    property int selected: 0
    property bool dirty: false
    property var current: rows.length ? rows[Math.min(selected, rows.length - 1)] : null
    property var bounds: extent()
    readonly property string configuredMain: (Store.config && Store.config.displays && Store.config.displays.main) || ""
    readonly property string effectiveMain: Store.mainMonitor || (rows.length ? rows[0].name : "")
    readonly property var enabledNames: rows.filter(r => r.enabled).map(r => r.name)
    readonly property var mainChoices: ["Auto (first connected)"].concat(enabledNames)

    function isMainMonitor(name) { return !!name && name === effectiveMain; }
    function setMainMonitor(name) { Store.set("displays.main", name || ""); }

    function dimensions(r) {
        let parts = r.mode.split('@')[0].split('x'), w = Number(parts[0]), h = Number(parts[1]);
        return r.transform % 2 ? [h / r.scale, w / r.scale] : [w / r.scale, h / r.scale];
    }
    function extent() {
        let x = 0, y = 0, right = 1920, bottom = 1080;
        if (rows.length) { x = Infinity; y = Infinity; right = -Infinity; bottom = -Infinity; }
        for (let r of rows) { let d = dimensions(r); x = Math.min(x, r.x); y = Math.min(y, r.y); right = Math.max(right, r.x + d[0]); bottom = Math.max(bottom, r.y + d[1]); }
        return { x: x, y: y, w: right - x, h: bottom - y };
    }
    function update(key, value) {
        let copy = JSON.parse(JSON.stringify(rows)); copy[selected][key] = value; rows = copy; dirty = true;
    }
    function place(index, x, y) {
        let copy = JSON.parse(JSON.stringify(rows)), r = copy[index], d = dimensions(r), threshold = 24 / diagram.factor;
        let bestX = threshold, bestY = threshold, sx = x, sy = y;
        for (let i = 0; i < copy.length; i++) if (i !== index && copy[i].enabled) {
            let o = copy[i], od = dimensions(o);
            for (let edge of [o.x, o.x + od[0], o.x - d[0], o.x + od[0] - d[0]]) if (Math.abs(x - edge) < bestX) { bestX = Math.abs(x - edge); sx = edge; }
            for (let edge of [o.y, o.y + od[1], o.y - d[1], o.y + od[1] - d[1]]) if (Math.abs(y - edge) < bestY) { bestY = Math.abs(y - edge); sy = edge; }
        }
        r.x = Math.round(sx); r.y = Math.round(sy); rows = copy; selected = index; dirty = true;
    }
    function resolutions() { return current ? [...new Set(current.modes.map(m => m.split('@')[0]))] : []; }
    function rates() { return current ? current.modes.filter(m => m.split('@')[0] === current.mode.split('@')[0]).map(m => m.split('@')[1]) : []; }
    function ratio(res) { let p = res.split('x'), a = Number(p[0]), b = Number(p[1]), x = a, y = b; while (y) { let t = y; y = x % y; x = t; } return (a / x) + ":" + (b / x); }
    function aspects() { return [...new Set(resolutions().map(r => ratio(r)))]; }
    function chooseResolution(res) { let old = current.mode.split('@')[1], choices = current.modes.filter(m => m.split('@')[0] === res); update('mode', choices.find(m => m.split('@')[1] === old) || choices[0]); }
    function reload() { rows = JSON.parse(JSON.stringify(Store.displays)); selected = Math.min(selected, Math.max(0, rows.length - 1)); dirty = false; }
    Component.onCompleted: { reload(); Store.send({ op: 'displays-list' }); }
    Connections { target: Store; function onDisplaysChanged() { root.reload(); } function onDisplayPreviewChanged() { if (!Store.displayPreview) Store.send({ op: 'displays-list' }); } }

    ColumnLayout {
        width: root.availableWidth; spacing: 14

        // Main monitor selector card (applies immediately across Island, Dock, Notifications, & Palette)
        Tile {
            Layout.fillWidth: true
            implicitHeight: mainMonCol.implicitHeight + 24
            border.color: root.configuredMain !== "" ? Qt.alpha(Store.accent, 0.50) : Store.colors.border
            ColumnLayout {
                id: mainMonCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                        color: Qt.alpha(Store.accent, 0.18)
                        IsleIcon { anchors.centerIn: parent; width: 18; height: 18; name: "monitor"; color: Store.accent }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        IsleText { text: "Main monitor"; font.pixelSize: 14; font.bold: true }
                        IsleText {
                            Layout.fillWidth: true
                            font.pixelSize: 11
                            color: Store.muted
                            wrapMode: Text.WordWrap
                            text: "Default display for the Island bar, Dock, Notifications, wallpaper palette, and XWayland primary output."
                        }
                    }
                    IsleCombo {
                        id: mainCombo
                        Layout.preferredWidth: 210
                        enabled: !Store.settingsPending["displays.main"] && root.enabledNames.length > 0
                        model: root.mainChoices
                        currentIndex: {
                            if (!root.configuredMain) return 0;
                            let idx = root.enabledNames.indexOf(root.configuredMain);
                            return idx >= 0 ? idx + 1 : 0;
                        }
                        onActivated: idx => root.setMainMonitor(idx <= 0 ? "" : root.enabledNames[idx - 1])
                    }
                }
            }
        }

        Rectangle {
            id: diagram
            Layout.fillWidth: true; Layout.preferredHeight: 300
            radius: 16; color: Store.colors.card; border.color: Store.colors.border; clip: true
            property real factor: Math.max(.001, Math.min((width - 80) / root.bounds.w, (height - 80) / root.bounds.h))
            property real originX: (width - root.bounds.w * factor) / 2 - root.bounds.x * factor
            property real originY: (height - root.bounds.h * factor) / 2 - root.bounds.y * factor
            Repeater {
                model: root.rows
                delegate: Rectangle {
                    id: display; required property var modelData; required property int index
                    readonly property bool isMain: root.isMainMonitor(modelData.name)
                    property var size: root.dimensions(modelData)
                    x: diagram.originX + modelData.x * diagram.factor; y: diagram.originY + modelData.y * diagram.factor
                    width: size[0] * diagram.factor; height: size[1] * diagram.factor
                    radius: 8; color: Qt.alpha(Store.accent, modelData.enabled ? (isMain ? .26 : .18) : .05)
                    border.color: root.selected === index ? Store.accent : (isMain ? Qt.alpha(Store.accent, .65) : Store.colors.border)
                    border.width: root.selected === index ? 2 : 1
                    opacity: modelData.enabled ? 1 : .5
                    Column {
                        anchors.centerIn: parent; width: parent.width - 8; spacing: 4
                        Rectangle {
                            visible: display.isMain && display.width >= 68
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: mainBadgeTxt.implicitWidth + 12
                            height: 18
                            radius: 9
                            color: Store.accent
                            IsleText {
                                id: mainBadgeTxt
                                anchors.centerIn: parent
                                text: "★ MAIN"
                                font.pixelSize: 9
                                font.bold: true
                                color: Store.colors.background
                            }
                        }
                        IsleText { width: parent.width; text: display.modelData.name; horizontalAlignment: Text.AlignHCenter; font.bold: true; font.pixelSize: 16; elide: Text.ElideRight }
                        IsleText { width: parent.width; text: Math.round(display.size[0]) + " × " + Math.round(display.size[1]); horizontalAlignment: Text.AlignHCenter; font.pixelSize: 11; color: Store.muted; elide: Text.ElideRight }
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        enabled: Store.displayPreview === null
                        property point start; property real oldX; property real oldY
                        onPressed: event => { root.selected = display.index; start = mapToItem(diagram, event.x, event.y); oldX = display.x; oldY = display.y; }
                        onPositionChanged: event => { if (pressed) { let p = mapToItem(diagram, event.x, event.y); display.x = oldX + p.x - start.x; display.y = oldY + p.y - start.y; } }
                        onReleased: { root.place(display.index, (display.x - diagram.originX) / diagram.factor, (display.y - diagram.originY) / diagram.factor); }
                    }
                }
            }
            IsleText { anchors.centerIn: parent; visible: !root.rows.length; text: "No displays loaded"; color: Store.muted }
        }
        RowLayout {
            Layout.fillWidth: true
            IsleCombo { Layout.fillWidth: true; model: root.rows.map(r => r.name + (root.isMainMonitor(r.name) ? "  ★ Main" : "")); currentIndex: root.selected; onActivated: root.selected = currentIndex }
            IsleButton {
                visible: root.current !== null
                text: (root.current && root.isMainMonitor(root.current.name)) ? "Main monitor" : "Set as main"
                iconName: "monitor"
                showText: true
                selected: !!(root.current && root.isMainMonitor(root.current.name))
                subtle: !(root.current && root.isMainMonitor(root.current.name))
                enabled: !!(root.current && root.current.enabled && !Store.settingsPending["displays.main"] && !root.isMainMonitor(root.current.name))
                hint: "Make this display your main monitor"
                onClicked: if (root.current) root.setMainMonitor(root.current.name)
            }
            IsleButton { iconName: "reboot"; subtle: true; hint: "Refresh displays"; enabled: Store.displayPreview === null; onClicked: Store.send({ op: 'displays-list' }) }
        }
        ColumnLayout {
            visible: root.current !== null; enabled: Store.displayPreview === null; Layout.fillWidth: true; spacing: 10
            IsleText { Layout.fillWidth: true; text: root.current ? root.current.description : ''; wrapMode: Text.WordWrap; color: Store.muted }
            GridLayout {
                Layout.fillWidth: true; columns: 2; columnSpacing: 18; rowSpacing: 12
                IsleText { text: "Resolution" }
                IsleCombo { Layout.fillWidth: true; model: root.resolutions(); currentIndex: root.current ? model.indexOf(root.current.mode.split('@')[0]) : -1; onActivated: root.chooseResolution(currentText) }
                IsleText { text: "Aspect ratio" }
                IsleCombo { Layout.fillWidth: true; model: root.aspects(); currentIndex: root.current ? model.indexOf(root.ratio(root.current.mode.split('@')[0])) : -1; onActivated: { let ratio = currentText; root.chooseResolution(root.resolutions().find(r => root.ratio(r) === ratio)); } }
                IsleText { text: "Refresh rate (Hz)" }
                IsleCombo { Layout.fillWidth: true; model: root.rates(); currentIndex: root.current ? model.indexOf(root.current.mode.split('@')[1]) : -1; onActivated: root.update('mode', root.current.mode.split('@')[0] + '@' + currentText) }
                IsleText { text: "Scale" }
                Field { Layout.fillWidth: true; text: root.current ? String(root.current.scale) : '1'; onEditingFinished: { let n = Number(text); if (isFinite(n)) root.update('scale', n); } }
                IsleText { text: "Orientation" }
                IsleCombo { Layout.fillWidth: true; model: ['Landscape', '90° clockwise', '180°', '270° clockwise', 'Mirrored', 'Mirrored 90°', 'Mirrored 180°', 'Mirrored 270°']; currentIndex: root.current ? root.current.transform : 0; onActivated: root.update('transform', currentIndex) }
                IsleText { text: "Position (X, Y)" }
                RowLayout {
                    Layout.fillWidth: true
                    Field { Layout.fillWidth: true; text: root.current ? String(root.current.x) : '0'; onEditingFinished: root.update('x', Number(text)) }
                    Field { Layout.fillWidth: true; text: root.current ? String(root.current.y) : '0'; onEditingFinished: root.update('y', Number(text)) }
                }
                IsleText { text: "Enabled" }
                Item {
                    Layout.preferredWidth: 44; Layout.preferredHeight: 24
                    Rectangle {
                        id: dispPill; anchors.fill: parent; radius: 12
                        readonly property bool on: !!(root.current && root.current.enabled)
                        color: on ? Store.accent : Qt.alpha(Store.colors.border, .75)
                        Behavior on color { ColorAnimation { duration: Store.motion ? 120 : 0 } }
                        Rectangle { width: 18; height: 18; radius: 9; y: 3; x: dispPill.on ? dispPill.width - width - 3 : 3; color: dispPill.on ? Store.colors.background : Store.ink; Behavior on x { NumberAnimation { duration: Store.motion ? 120 : 0; easing.type: Easing.OutCubic } } }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.current) root.update('enabled', !root.current.enabled) }
                }
            }
            IsleButton { text: "Preview changes"; iconName: "monitor"; showText: true; selected: root.dirty; enabled: root.dirty; hint: "Reverts in 20s unless confirmed"; onClicked: Store.send({ op: 'displays-preview', displays: root.rows }) }
        }
    }
}
