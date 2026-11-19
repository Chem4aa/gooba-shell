import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
    id:root
    function matches(app,value){return app.id===value || app.id.endsWith("/"+value) || (app.id==="gooba-files" && value.split('/').pop()==="gooba-files.desktop") || app.title.toLowerCase().split(" (")[0]===value.toLowerCase();}
    clip:true;contentWidth:availableWidth
    Component.onCompleted:Store.send({op:"applications"})
    ColumnLayout {
        width:root.availableWidth;spacing:14
        IsleText{text:"Choose the applications opened by your Super shortcuts.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
        Repeater {
            model:[{key:"browser",title:"Web browser",shortcut:"Super+W"},{key:"fileExplorer",title:"File explorer",shortcut:"Super+E"},{key:"terminal",title:"Terminal",shortcut:"Super+T"},{key:"notepad",title:"Notepad",shortcut:"Super+N"}]
            delegate:Tile {
                id:row
                required property var modelData
                Layout.fillWidth:true;implicitHeight:90
                RowLayout {
                    anchors.fill:parent;anchors.margins:16;spacing:18
                    ColumnLayout {
                        Layout.fillWidth:true
                        IsleText{text:row.modelData.title;font.pixelSize:17}
                        IsleText{text:row.modelData.shortcut;color:Store.accent}
                    }
                    IsleCombo {
                        id:picker
                        Layout.preferredWidth:300
                        objectName:"default-app-"+row.modelData.key
                        model:Store.applications.filter(app=>(app.roles || []).indexOf(row.modelData.key)>=0);textRole:"title"
                        currentIndex:model.findIndex(a=>root.matches(a,Store.config.applications[row.modelData.key]))
                        displayText:currentIndex>=0?currentText:count?"Choose application…":"No matching apps found"
                        enabled:count>0
                        onActivated:Store.set("applications."+row.modelData.key,model[currentIndex].id)
                        palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent
                    }
                }
            }
        }
    }
}
