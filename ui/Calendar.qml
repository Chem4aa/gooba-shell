import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    property date displayed: new Date()
    spacing: 10
    RowLayout {
        IsleButton { text: "‹"; subtle: Store.slimeTheme; onClicked: root.displayed = new Date(root.displayed.getFullYear(), root.displayed.getMonth() - 1, 1) }
        IsleText { text: Qt.formatDate(root.displayed, "MMMM yyyy"); font.pixelSize: Store.slimeTheme ? 20 : 24; font.bold: Store.slimeTheme; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
        IsleButton { text: "›"; subtle: Store.slimeTheme; onClicked: root.displayed = new Date(root.displayed.getFullYear(), root.displayed.getMonth() + 1, 1) }
    }
    DayOfWeekRow {
        Layout.fillWidth: true
        locale: Qt.locale()
        delegate: IsleText { required property string shortName; text: shortName; horizontalAlignment: Text.AlignHCenter; color: Store.muted; font.pixelSize: 11 }
    }
    MonthGrid {
        Layout.fillWidth: true
        Layout.fillHeight: true
        month: root.displayed.getMonth()
        year: root.displayed.getFullYear()
        locale: Qt.locale()
        delegate: Item {
            required property var model
            // Glowing circular slime droplet for today (matches 07-slime-panels-utility.jpg)
            Rectangle {
                visible: Store.slimeTheme && model.today
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.86
                height: width
                radius: width / 2
                color: Qt.alpha(Store.accent, 0.28)
            }
            Rectangle {
                anchors.centerIn: parent
                width: Store.slimeTheme ? Math.min(parent.width, parent.height) * 0.68 : parent.width
                height: Store.slimeTheme ? width : parent.height
                radius: Store.slimeTheme ? width / 2 : 10
                color: model.today ? Store.accent : "transparent"
            }
            IsleText {
                anchors.centerIn: parent
                text: model.day
                font.bold: model.today
                color: model.today ? Store.colors.background : Store.ink
                opacity: model.month === root.displayed.getMonth() ? 1 : 0.28
                font.pixelSize: Store.slimeTheme ? 15 : 18
            }
        }
    }
}
