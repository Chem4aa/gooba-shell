import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    property date displayed: new Date()
    property string selectedDateKey: ""
    property bool editorOpen: false
    spacing: Store.slimeTheme ? 10 : 8

    Component.onCompleted: if (Store.slimeTheme) Store.send({op: "calendar-events"})

    // Built-in recurring special days (MM-DD) combined with user-saved Store.calendarEvents (YYYY-MM-DD)
    readonly property var holidays: ({
        "01-01": "New Year's Day",
        "02-14": "Valentine's Day",
        "05-01": "Labor Day",
        "07-28": "Independence Day",
        "10-31": "Halloween",
        "12-25": "Christmas",
        "12-31": "New Year's Eve"
    })

    function pad2(n) { return n < 10 ? "0" + n : String(n); }
    function dateKey(y, m0, d) { return y + "-" + pad2(m0 + 1) + "-" + pad2(d); }
    function mmddKey(m0, d) { return pad2(m0 + 1) + "-" + pad2(d); }

    function specialFor(y, m0, d) {
        let dk = dateKey(y, m0, d);
        let evs = Store.calendarEvents || {};
        if (evs[dk] && evs[dk].label) return {label: evs[dk].label, kind: "custom", key: dk};
        let hk = mmddKey(m0, d);
        if (holidays[hk]) return {label: holidays[hk], kind: "holiday", key: dk};
        return null;
    }

    readonly property var monthAgenda: {
        let out = [];
        let y = displayed.getFullYear(), m0 = displayed.getMonth();
        let daysInMonth = new Date(y, m0 + 1, 0).getDate();
        let evs = Store.calendarEvents || {};
        for (let d = 1; d <= daysInMonth; d++) {
            let dk = dateKey(y, m0, d);
            if (evs[dk] && evs[dk].label) out.push({day: d, key: dk, label: evs[dk].label, kind: "custom"});
            else if (holidays[mmddKey(m0, d)]) out.push({day: d, key: dk, label: holidays[mmddKey(m0, d)], kind: "holiday"});
        }
        return out;
    }

    function openDayEditor(y, m0, d) {
        let dk = dateKey(y, m0, d);
        selectedDateKey = dk;
        let evs = Store.calendarEvents || {};
        dayField.text = (evs[dk] && evs[dk].label) ? evs[dk].label : "";
        editorOpen = true;
        dayField.forceActiveFocus();
    }

    // ---- Month Header ----
    RowLayout {
        Layout.fillWidth: true
        IsleButton { text: "‹"; subtle: Store.slimeTheme; implicitWidth: 34; implicitHeight: 34; onClicked: root.displayed = new Date(root.displayed.getFullYear(), root.displayed.getMonth() - 1, 1) }
        Item {
            Layout.fillWidth: true; implicitHeight: 34
            IsleText {
                anchors.centerIn: parent
                text: Qt.formatDate(root.displayed, "MMMM yyyy")
                font.pixelSize: Store.slimeTheme ? 20 : 24
                font.bold: Store.slimeTheme
                color: monthHit.containsMouse ? Store.accent : Store.ink
            }
            MouseArea { id: monthHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.displayed = new Date() }
            IsleToolTip { visible: monthHit.containsMouse; text: "Jump to current month" }
        }
        IsleButton { text: "›"; subtle: Store.slimeTheme; implicitWidth: 34; implicitHeight: 34; onClicked: root.displayed = new Date(root.displayed.getFullYear(), root.displayed.getMonth() + 1, 1) }
    }

    // ---- Day of Week Row ----
    DayOfWeekRow {
        Layout.fillWidth: true
        locale: Qt.locale()
        delegate: IsleText {
            required property string shortName
            required property int index
            readonly property bool isWeekend: index === 0 || index === 6
            text: Store.slimeTheme ? shortName.slice(0, 2) : shortName
            horizontalAlignment: Text.AlignHCenter
            color: (Store.slimeTheme && isWeekend) ? Qt.alpha(Store.accent, 0.78) : Store.muted
            font.pixelSize: 11
            font.bold: Store.slimeTheme
        }
    }

    // ---- Style B Pill Cells Grid (Slime) / Classic Grid (Legacy) ----
    MonthGrid {
        Layout.fillWidth: true
        Layout.fillHeight: true
        month: root.displayed.getMonth()
        year: root.displayed.getFullYear()
        locale: Qt.locale()

        delegate: Item {
            id: cell
            required property var model
            readonly property bool inMonth: model.month === root.displayed.getMonth()
            readonly property int dow: model.date.getDay()
            readonly property bool isWeekend: dow === 0 || dow === 6
            readonly property var special: inMonth ? root.specialFor(model.year, model.month, model.day) : null
            readonly property bool isHoliday: !!special && special.kind === "holiday"
            readonly property bool isCustom: !!special && special.kind === "custom"
            readonly property string dk: root.dateKey(model.year, model.month, model.day)
            readonly property bool isSelected: root.selectedDateKey === dk && root.editorOpen

            // ---- SLIME STYLE B: Elevated Rounded Pill Cells + Special-Day Backgrounds ----
            Item {
                visible: Store.slimeTheme
                anchors.fill: parent
                anchors.margins: 3

                // Soft luminous halo behind Today or Special days
                Rectangle {
                    visible: model.today || !!cell.special || cell.isSelected
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height + 12) + 4
                    height: Math.min(parent.height, 36) + 4
                    radius: height / 2
                    color: Qt.alpha(cell.isHoliday ? Qt.tint(Store.accent, "#55ff9ec4") : Store.accent, model.today ? 0.30 : 0.16)
                }

                // Pill body (every day has a crisp dark-glass pill so days stand out cleanly)
                Rectangle {
                    id: pill
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height + 12)
                    height: Math.min(parent.height, 36)
                    radius: height / 2
                    color: model.today
                        ? Store.accent
                        : cell.isHoliday
                            ? Qt.alpha(Qt.tint(Store.accent, "#66ffa4c8"), cellMouse.containsMouse ? 0.44 : 0.30)
                            : cell.isCustom
                                ? Qt.alpha(Store.accent, cellMouse.containsMouse ? 0.42 : 0.28)
                                : !cell.inMonth
                                    ? Qt.alpha(Store.colors.card, 0.26)
                                    : cell.isWeekend
                                        ? Qt.alpha(Store.accent, cellMouse.containsMouse ? 0.22 : 0.11)
                                        : Qt.alpha(Store.colors.card, cellMouse.containsMouse ? 0.92 : 0.72)
                    border.width: (model.today || cell.isSelected || !!cell.special) ? 1.2 : 1
                    border.color: model.today
                        ? Qt.lighter(Store.accent, 1.18)
                        : cell.isSelected
                            ? Store.accent
                            : cell.isHoliday
                                ? Qt.alpha(Qt.tint(Store.accent, "#66ffa4c8"), 0.75)
                                : cell.isCustom
                                    ? Qt.alpha(Store.accent, 0.72)
                                    : cellMouse.containsMouse
                                        ? Qt.alpha(Store.accent, 0.48)
                                        : Qt.alpha(Store.colors.border, cell.inMonth ? 0.45 : 0.18)
                    Behavior on color { ColorAnimation { duration: Store.motion ? 100 : 0 } }

                    // Minimalist day numeral
                    IsleText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.special && !model.today ? -2 : 0
                        text: model.day < 10 && (model.today || !!cell.special) ? ("0" + model.day) : String(model.day)
                        font.bold: model.today || !!cell.special
                        font.pixelSize: 13
                        color: model.today ? Store.colors.background : Store.ink
                        opacity: cell.inMonth ? 1.0 : 0.26
                    }

                    // Subtle glowing indicator dot on special days
                    Rectangle {
                        visible: !!cell.special && !model.today
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: 4; height: 4; radius: 2
                        color: cell.isHoliday ? Qt.lighter(Qt.tint(Store.accent, "#77ff9ec4"), 1.25) : Qt.lighter(Store.accent, 1.25)
                    }
                }

                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: cell.inMonth
                    cursorShape: cell.inMonth ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.openDayEditor(model.year, model.month, model.day)
                }
                IsleToolTip {
                    visible: cellMouse.containsMouse && cell.inMonth
                    text: cell.special ? (cell.special.label + " · Click to edit") : "Click to mark special day"
                }
            }

            // ---- LEGACY DAY CELL ----
            Rectangle {
                visible: !Store.slimeTheme
                anchors.fill: parent
                color: model.today ? Store.accent : "transparent"
                radius: 10
                IsleText {
                    anchors.centerIn: parent
                    text: model.day
                    color: model.today ? Store.colors.background : Store.ink
                    opacity: cell.inMonth ? 1 : 0.3
                    font.pixelSize: 18
                }
            }
        }
    }

    // ---- Inline Special Day Editor (Slime mode, opens on clicking any day) ----
    Tile {
        visible: Store.slimeTheme && root.editorOpen
        glowing: true
        Layout.fillWidth: true
        implicitHeight: 44
        radius: 16
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8; spacing: 8
            IsleText { text: root.selectedDateKey; font.pixelSize: 11; font.bold: true; color: Store.accent }
            Field {
                id: dayField
                Layout.fillWidth: true; implicitHeight: 30
                placeholderText: "Label this special day (blank to clear)…"
                onAccepted: { Store.send({op: "calendar-event-set", date: root.selectedDateKey, label: text}); root.editorOpen = false; }
            }
            IsleButton { text: "Save"; showText: true; selected: true; implicitHeight: 30; onClicked: { Store.send({op: "calendar-event-set", date: root.selectedDateKey, label: dayField.text}); root.editorOpen = false; } }
            IsleButton { iconName: "close"; iconSize: 14; implicitWidth: 28; implicitHeight: 28; subtle: true; onClicked: root.editorOpen = false }
        }
    }

    // ---- Style B Compact Agenda Strip (lists month's special days) ----
    Tile {
        visible: Store.slimeTheme && !root.editorOpen
        Layout.fillWidth: true
        implicitHeight: 38
        radius: 19
        color: Qt.alpha(Store.colors.card, 0.58)
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
            Repeater {
                model: root.monthAgenda.slice(0, 4)
                delegate: Item {
                    required property var modelData
                    implicitWidth: tagRow.implicitWidth
                    implicitHeight: 26
                    RowLayout {
                        id: tagRow
                        anchors.centerIn: parent; spacing: 6
                        Rectangle {
                            width: 7; height: 7; radius: 3.5
                            color: modelData.kind === "holiday" ? Qt.tint(Store.accent, "#66ffa4c8") : Store.accent
                        }
                        IsleText {
                            text: root.pad2(modelData.day) + " · " + modelData.label
                            font.pixelSize: 11
                            color: tagHit.containsMouse ? Store.accent : Store.ink
                            elide: Text.ElideRight
                            Layout.maximumWidth: 165
                        }
                    }
                    MouseArea {
                        id: tagHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let parts = modelData.key.split("-");
                            root.openDayEditor(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]));
                        }
                    }
                }
            }
            IsleText {
                visible: root.monthAgenda.length === 0
                text: "Click any day to mark a special date"
                font.pixelSize: 11
                color: Store.muted
                Layout.fillWidth: true
            }
            Item { Layout.fillWidth: true; visible: root.monthAgenda.length > 0 }
        }
    }
}
