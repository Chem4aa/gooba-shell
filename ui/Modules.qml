import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "Defaults.js" as Defaults
ScrollView {
    id:root
    property string target:"dashboard"
    clip:true;contentWidth:availableWidth
    ColumnLayout {
        width:root.availableWidth;spacing:10
        RowLayout {
            IsleButton{text:"Home widgets";selected:root.target==="dashboard";onClicked:root.target="dashboard"}
            IsleButton{text:"Bar modules";selected:root.target==="bar";onClicked:root.target="bar"}
            IsleButton{text:"Navigation";selected:root.target==="rail";onClicked:root.target="rail"}
        }
        IsleText{text:root.target==="rail"?"Reorder panel icons":"Enable modules, reorder them, and resize Home cards.";color:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        Repeater {
            model:root.target==="rail"?Store.config.dashboard.rail:Store.config[root.target].modules
            delegate:Tile {
                required property string modelData
                required property int index
                Layout.fillWidth:true;implicitHeight:56
                RowLayout {
                    anchors.fill:parent;anchors.margins:8
                    IsleText{text:"⠿  "+Store.pretty(modelData);Layout.fillWidth:true}
                    IsleButton{text:"↑";hint:"Move earlier";enabled:index>0;onClicked:Store.reorder(root.target==="rail"?"dashboard.rail":root.target+".modules",index,-1)}
                    IsleButton{text:"↓";hint:"Move later";onClicked:Store.reorder(root.target==="rail"?"dashboard.rail":root.target+".modules",index,1)}
                    IsleButton{visible:root.target==="dashboard";text:(Store.config.dashboard.sizes[modelData] || 1)+" columns";onClicked:{let v=Object.assign({},Store.config.dashboard.sizes);v[modelData]=v[modelData]%4+1;Store.set("dashboard.sizes",v)}}
                    IsleButton{text:"×";hint:"Disable module";visible:root.target!=="rail";onClicked:Store.moduleToggle(root.target+".modules",modelData)}
                }
            }
        }
        Flow {
            Layout.fillWidth:true;spacing:8
            Repeater {
                model:root.target==="rail"?[]:(root.target==="bar"?Defaults.barModules:Defaults.config[root.target].modules).filter(x=>Store.config[root.target].modules.indexOf(x)<0)
                delegate:IsleButton{required property string modelData;text:"+ "+Store.pretty(modelData);onClicked:Store.moduleToggle(root.target+".modules",modelData)}
            }
        }
    }
}
