import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    property date displayed:new Date()
    RowLayout {
        IsleButton{text:"‹";onClicked:root.displayed=new Date(root.displayed.getFullYear(),root.displayed.getMonth()-1,1)}
        IsleText{text:Qt.formatDate(root.displayed,"MMMM yyyy");font.pixelSize:24;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter}
        IsleButton{text:"›";onClicked:root.displayed=new Date(root.displayed.getFullYear(),root.displayed.getMonth()+1,1)}
    }
    DayOfWeekRow{Layout.fillWidth:true;locale:Qt.locale();delegate:IsleText{required property string shortName;text:shortName;horizontalAlignment:Text.AlignHCenter;color:Store.muted}}
    MonthGrid {
        Layout.fillWidth:true;Layout.fillHeight:true;month:root.displayed.getMonth();year:root.displayed.getFullYear();locale:Qt.locale()
        delegate:Rectangle {
            required property var model
            color:model.today?Store.accent:"transparent";radius:10
            IsleText{anchors.centerIn:parent;text:model.day;color:model.today?Store.colors.background:Store.ink;opacity:model.month===root.displayed.getMonth()?1:.3;font.pixelSize:18}
        }
    }
}
