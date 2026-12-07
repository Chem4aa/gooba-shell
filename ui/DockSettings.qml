import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root;spacing:8
    Component.onCompleted:Store.send({op:"applications"})
    IsleText{text:"Pinned apps";font.pixelSize:15;font.bold:true}
    Repeater {
        model:Store.config.dock.pins
        delegate:RowLayout {
            required property var modelData
            required property int index
            Layout.fillWidth:true;spacing:4
            IsleText{text:{let a=Store.applications.find(a=>a.id===parent.modelData);return a?a.title:Store.pretty(parent.modelData)} Layout.fillWidth:true;elide:Text.ElideRight}
            IsleButton{iconName:"up";iconSize:15;subtle:true;hint:"Move up";enabled:parent.index>0;onClicked:Store.reorder("dock.pins",parent.index,-1)}
            IsleButton{iconName:"forward";iconSize:15;subtle:true;hint:"Move down";enabled:parent.index<Store.config.dock.pins.length-1;onClicked:Store.reorder("dock.pins",parent.index,1)}
            IsleButton{iconName:"close";iconSize:15;subtle:true;hint:"Unpin";onClicked:Store.send({op:"dock-pin",value:parent.modelData})}
        }
    }
    RowLayout {
        IsleCombo{id:apps;model:Store.applications;textRole:"title";Layout.fillWidth:true;palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent}
        IsleButton{iconName:"plus";hint:"Pin app";enabled:apps.currentIndex>=0 && !Store.config.dock.pins.includes(Store.applications[apps.currentIndex].id);onClicked:Store.send({op:"dock-pin",value:Store.applications[apps.currentIndex].id})}
    }
}
