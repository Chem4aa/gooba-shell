import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
ColumnLayout {
    id:root
    spacing:12
    Component.onCompleted:if(visible)field.forceActiveFocus()
    onVisibleChanged:if(visible)field.forceActiveFocus()
    RowLayout {
        Layout.fillWidth:true;spacing:12
        BrandIcon{visible:Store.slimeTheme;color:Store.accent;Layout.preferredWidth:28;Layout.preferredHeight:28}
        IsleIcon{visible:!Store.slimeTheme;name:"search";color:Store.accent;Layout.preferredWidth:26;Layout.preferredHeight:26}
    Field {
        id:field;Layout.fillWidth:true;implicitHeight:48
        placeholderText:"Search apps, windows, actions, or calculate…"
        text:Store.query
        onTextEdited:Store.search(text)
        Keys.onDownPressed:list.currentIndex=Math.min(list.count-1,list.currentIndex+1)
        Keys.onUpPressed:list.currentIndex=Math.max(0,list.currentIndex-1)
        onAccepted:Store.activate(Store.results[list.currentIndex])
        Keys.onEscapePressed:Store.back()
        Connections{target:Store;function onQueryChanged(){if(field.text!==Store.query)field.text=Store.query}}
    }
    }
    ListView {
        id:list;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:6
        model:Store.results;currentIndex:0
        onCountChanged:currentIndex=0
        delegate:IsleButton {
            required property var modelData
            required property int index
            width:list.width;implicitHeight:Store.slimeTheme?48:54;selected:ListView.isCurrentItem;subtle:Store.slimeTheme && !ListView.isCurrentItem
            iconName:modelData.kind==="app"?"modules":modelData.kind==="window"?"monitor":modelData.kind==="calculation"?"calculator":(["settings","wallpaper","notifications","home","session"].indexOf(modelData.id)>=0?modelData.id:"action")
            iconSize:24;showText:true;alignLeft:true
            iconSource:modelData.kind==="app" && modelData.icon?(modelData.icon.startsWith("/")?"file://"+modelData.icon:Store.themedIcon(modelData.icon)):""
            text:modelData.title+"   ·   "+(modelData.detail || modelData.kind)
            onClicked:Store.activate(modelData)
        }
        IsleText{anchors.centerIn:parent;visible:list.count===0;text:Store.query?"No results":"Start typing to search";color:Store.muted}
    }
    IsleText{text:"↑ ↓  Navigate     Enter  Open     Esc  Back";color:Store.muted;font.pixelSize:11}
}
