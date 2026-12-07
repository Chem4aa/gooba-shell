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
            IsleButton{text:"Home";selected:root.target==="dashboard";subtle:root.target!=="dashboard";onClicked:root.target="dashboard"}
            IsleButton{text:"Bar";selected:root.target==="bar";subtle:root.target!=="bar";onClicked:root.target="bar"}
            IsleButton{text:"Rail";selected:root.target==="rail";subtle:root.target!=="rail";onClicked:root.target="rail"}
        }
        Repeater {
            model:root.target==="rail"?Store.config.dashboard.rail:Store.config[root.target].modules
            delegate:Tile {
                required property string modelData
                required property int index
                Layout.fillWidth:true;implicitHeight:50
                RowLayout {
                    anchors.fill:parent;anchors.leftMargin:12;anchors.rightMargin:8;spacing:6
                    IsleText{text:Store.pretty(modelData);Layout.fillWidth:true}
                    IsleButton{iconName:"up";iconSize:15;subtle:true;hint:"Move up";enabled:index>0;onClicked:Store.reorder(root.target==="rail"?"dashboard.rail":root.target+".modules",index,-1)}
                    IsleButton{iconName:"forward";iconSize:15;subtle:true;hint:"Move down";enabled:index<(root.target==="rail"?Store.config.dashboard.rail.length:Store.config[root.target].modules.length)-1;onClicked:Store.reorder(root.target==="rail"?"dashboard.rail":root.target+".modules",index,1)}
                    IsleButton{visible:root.target==="dashboard";text:(Store.config.dashboard.sizes[modelData] || 1)+" col";subtle:true;hint:"Cycle card span";onClicked:{let v=Object.assign({},Store.config.dashboard.sizes);v[modelData]=v[modelData]%4+1;Store.set("dashboard.sizes",v)}}
                    IsleButton{iconName:"close";iconSize:15;subtle:true;hint:"Hide";visible:root.target!=="rail";onClicked:Store.moduleToggle(root.target+".modules",modelData)}
                }
            }
        }
        Flow {
            Layout.fillWidth:true;spacing:8
            Repeater {
                model:root.target==="rail"?[]:(root.target==="bar"?Defaults.barModules:Defaults.config[root.target].modules).filter(x=>Store.config[root.target].modules.indexOf(x)<0)
                delegate:IsleButton{required property string modelData;iconName:"plus";iconSize:14;text:Store.pretty(modelData);showText:true;subtle:true;onClicked:Store.moduleToggle(root.target+".modules",modelData)}
            }
        }
    }
}
