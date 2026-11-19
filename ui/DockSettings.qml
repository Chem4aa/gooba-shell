import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    Component.onCompleted:Store.send({op:"applications"})
    IsleText{text:"Pinned apps";font.pixelSize:18}
    IsleText{text:"Default-app pins follow your choices in Default apps. Add other installed apps below; use arrows to reorder.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
    Repeater {
        model:Store.config.dock.pins
        delegate:RowLayout {
            required property string modelData
            required property int index
            Layout.fillWidth:true
            IsleText{text:{let a=Store.applications.find(a=>a.id===parent.modelData);return a?a.title:Store.pretty(parent.modelData)} Layout.fillWidth:true;elide:Text.ElideRight}
            IsleButton{text:"↑";enabled:parent.index>0;onClicked:Store.reorder("dock.pins",parent.index,-1)}
            IsleButton{text:"↓";enabled:parent.index<Store.config.dock.pins.length-1;onClicked:Store.reorder("dock.pins",parent.index,1)}
            IsleButton{text:"Remove";onClicked:Store.send({op:"dock-pin",value:parent.modelData})}
        }
    }
    RowLayout {
        IsleCombo{id:apps;model:Store.applications;textRole:"title";Layout.fillWidth:true;palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent}
        IsleButton{text:"Add app";enabled:apps.currentIndex>=0 && !Store.config.dock.pins.includes(Store.applications[apps.currentIndex].id);onClicked:Store.send({op:"dock-pin",value:Store.applications[apps.currentIndex].id})}
    }
}
