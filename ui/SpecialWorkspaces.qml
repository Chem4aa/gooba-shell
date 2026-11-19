import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
    id:root
    clip:true;contentWidth:availableWidth
    Component.onCompleted:Store.send({op:"special-list"})
    ColumnLayout {
        width:root.availableWidth;spacing:12
        IsleText{text:"Special workspaces";font.pixelSize:22}
        IsleText{text:"Show an overlay workspace, or send the previously focused app to it. Existing Discord and music rules remain in place.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
        Repeater {
            model:Store.specialWorkspaces
            delegate:ColumnLayout {
                id:workspace;required property var modelData
                Layout.fillWidth:true
                RowLayout {
                    IsleIcon{name:"windows";color:Store.accent;Layout.preferredWidth:22;Layout.preferredHeight:22}
                    IsleText{text:workspace.modelData.name+" · "+workspace.modelData.windows.length;Layout.fillWidth:true}
                    IsleButton{text:"Show / hide";onClicked:Store.send({op:"special-toggle",value:workspace.modelData.name})}
                    IsleButton{text:"Move app here";onClicked:Store.send({op:"special-move",value:workspace.modelData.name})}
                }
                Repeater {
                    model:workspace.modelData.windows
                    delegate:RowLayout {
                        required property var modelData
                        Layout.fillWidth:true
                        IsleText{text:parent.modelData.title;Layout.fillWidth:true;elide:Text.ElideRight;color:Store.muted}
                        IsleButton{text:"Return to desktop";onClicked:Store.send({op:"special-restore",value:workspace.modelData.name,address:parent.modelData.address})}
                    }
                }
                Rectangle{Layout.fillWidth:true;height:1;color:Store.colors.border}
            }
        }
    }
}
