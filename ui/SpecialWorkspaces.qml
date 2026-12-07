import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
    id:root
    clip:true;contentWidth:availableWidth
    Component.onCompleted:Store.send({op:"special-list"})
    ColumnLayout {
        width:root.availableWidth;spacing:10
        Repeater {
            model:Store.specialWorkspaces
            delegate:ColumnLayout {
                id:workspace;required property var modelData
                Layout.fillWidth:true;spacing:6
                RowLayout {
                    IsleIcon{name:"windows";color:Store.accent;Layout.preferredWidth:20;Layout.preferredHeight:20}
                    IsleText{text:workspace.modelData.name+" · "+workspace.modelData.windows.length;Layout.fillWidth:true;font.bold:true}
                    IsleButton{iconName:"windows";subtle:true;hint:"Show / hide workspace";onClicked:Store.send({op:"special-toggle",value:workspace.modelData.name})}
                    IsleButton{iconName:"plus";subtle:true;hint:"Move active app here";onClicked:Store.send({op:"special-move",value:workspace.modelData.name})}
                }
                Repeater {
                    model:workspace.modelData.windows
                    delegate:RowLayout {
                        required property var modelData
                        Layout.fillWidth:true
                        IsleText{text:parent.modelData.title;Layout.fillWidth:true;elide:Text.ElideRight;color:Store.muted;font.pixelSize:12}
                        IsleButton{iconName:"forward";iconSize:15;subtle:true;hint:"Return to desktop";onClicked:Store.send({op:"special-restore",value:workspace.modelData.name,address:parent.modelData.address})}
                    }
                }
                Rectangle{Layout.fillWidth:true;height:1;color:Store.colors.border}
            }
        }
    }
}
