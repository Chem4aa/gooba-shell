import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
    id: root
    property int columns: width<620?2:4
    ScrollView {
        id:scroll
        anchors.fill: parent
        clip:true
        contentWidth:availableWidth
        GridLayout {
            width:scroll.availableWidth
            columns:root.columns;columnSpacing:12;rowSpacing:12
            Repeater {
                model:Store.config.dashboard.modules
                delegate:Tile {
                    id:tile
                    required property string modelData
                    required property int index
                    Layout.columnSpan:Math.min(root.columns,Store.config.dashboard.sizes[modelData] || 1)
                    Layout.fillWidth:true
                    Layout.preferredHeight:(Store.editWidgets?220:174)+(tile.modelData==="system"?Math.max(0,(Store.state.gpus || []).length-1)*30:0)
                    clip:true
                    ColumnLayout {
                        anchors.fill:parent;anchors.margins:16;spacing:9
                        RowLayout {
                            visible:Store.editWidgets
                            IsleText{text:Store.pretty(tile.modelData);Layout.fillWidth:true;color:Store.muted}
                            IsleButton{text:"‹";hint:"Move earlier";onClicked:Store.reorder("dashboard.modules",tile.index,-1)}
                            IsleButton{text:"›";hint:"Move later";onClicked:Store.reorder("dashboard.modules",tile.index,1)}
                            IsleButton{text:"↔";hint:"Change card span";onClicked:{let sizes=Object.assign({},Store.config.dashboard.sizes);sizes[tile.modelData]=sizes[tile.modelData]%4+1;Store.set("dashboard.sizes",sizes)}}
                        }
                        Loader {
                            Layout.fillWidth:true;Layout.fillHeight:true
                            sourceComponent:tile.modelData==="user"?userCard:tile.modelData==="date"?dateCard:tile.modelData==="system"?systemCard:tile.modelData==="media"?mediaCard:controlsCard
                        }
                    }
                }
            }
            IsleText {visible:Store.config.dashboard.modules.length===0;text:"No widgets enabled. Open Modules to add some.";Layout.columnSpan:root.columns;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        }
    }
    Component {
        id:userCard
        RowLayout {
            spacing:16
            ProfileAvatar {
                Layout.preferredWidth:64;Layout.preferredHeight:64
                imageSource:Store.state.avatar || ""
                initials:Store.state.user?Store.state.user[0].toUpperCase():"◈"
                onClicked:Store.send({op:"profile-select"})
            }
            ColumnLayout {
                Layout.fillWidth:true;spacing:5
                IsleText {text:Store.now.getHours()<12?"Good morning,":"Welcome back,";color:Store.muted;Layout.fillWidth:true}
                IsleText {text:Store.state.user || "Your desktop";font.pixelSize:24;font.bold:true;Layout.fillWidth:true}
                IsleText {text:"Arch · Hyprland";color:Store.accent;Layout.fillWidth:true}
            }
        }
    }
    Component {
        id:dateCard
        ColumnLayout {
            spacing:0
            IsleText{text:Qt.formatDate(Store.now,"dddd");color:Store.muted;Layout.alignment:Qt.AlignHCenter}
            IsleText{text:Qt.formatDate(Store.now,"dd");font.pixelSize:54;font.bold:true;color:Store.accent;Layout.alignment:Qt.AlignHCenter}
            IsleText{text:Qt.formatDate(Store.now,"MMMM");Layout.alignment:Qt.AlignHCenter}
            MouseArea{Layout.fillWidth:true;Layout.preferredHeight:20;onClicked:Store.open("calendar");cursorShape:Qt.PointingHandCursor;IsleText{anchors.centerIn:parent;text:"Calendar ›";font.pixelSize:11;color:Store.muted}}
        }
    }
    Component {
        id:systemCard
        ColumnLayout {
            spacing:8
            Repeater {
                model:[{icon:"cpu",name:"CPU",value:Store.state.cpu}, {icon:"memory",name:"RAM",value:Store.state.memory}].concat(
                    (Store.state.gpus || []).length ? Store.state.gpus.map(g=>({icon:"gpu",name:g.name,label:"GPU"+(Store.state.gpus.length>1?" "+g.id.replace("card",""):""),value:g.usage})) : [{icon:"gpu",name:"GPU telemetry unavailable",label:"GPU",value:null}])
                delegate:RowLayout {
                    required property var modelData
                    Layout.fillWidth:true;spacing:8
                    Item {
                        Layout.preferredWidth:22;Layout.preferredHeight:24
                        IsleIcon{anchors.centerIn:parent;width:21;height:21;name:modelData.icon;color:Store.muted}
                        HoverHandler{id:metricHover}
                        IsleToolTip{visible:metricHover.hovered;text:modelData.name}
                        Accessible.name:modelData.name
                    }
                    IsleText{text:modelData.label || modelData.name;font.pixelSize:10;Layout.preferredWidth:37;color:Store.muted}
                    Rectangle {
                        Layout.fillWidth:true;height:5;radius:3;color:Store.colors.border
                        Rectangle{width:parent.width*Math.max(0,Math.min(100,modelData.value || 0))/100;height:5;radius:3;color:Store.accent}
                    }
                    IsleText{text:modelData.value===null || modelData.value===undefined?"—":modelData.value+"%";font.pixelSize:12;Layout.preferredWidth:37;horizontalAlignment:Text.AlignRight;Accessible.name:modelData.name+" "+text}
                }
            }
            IsleButton{Layout.fillWidth:true;implicitHeight:28;iconName:"cpu";text:"Usage graphs";showText:true;subtle:true;onClicked:Store.open("usage")}
        }
    }

    Component {
        id:mediaCard
        RowLayout {
            spacing:16
            Rectangle {
                Layout.preferredWidth:100;Layout.preferredHeight:110;radius:12;color:Qt.alpha(Store.accent,.12);clip:true
                IsleIcon{anchors.centerIn:parent;name:"media";color:Store.accent;width:42;height:42}
                Image{anchors.fill:parent;source:Store.state.media.art || "";fillMode:Image.PreserveAspectCrop;asynchronous:true;visible:status===Image.Ready}
            }
            ColumnLayout {
                Layout.fillWidth:true
                IsleText{text:"NOW PLAYING";font.pixelSize:10;color:Store.muted;Layout.fillWidth:true}
                IsleText{text:Store.state.media.title;font.pixelSize:20;font.bold:true;Layout.fillWidth:true}
                IsleText{text:Store.state.media.artist || "Start a media player";color:Store.muted;Layout.fillWidth:true}
                Range{Layout.fillWidth:true;visible:(Store.state.media.length || 0)>0;from:0;to:Math.max(1,Store.state.media.length || 1);value:Store.state.media.position || 0;onPressedChanged:if(!pressed)Store.send({op:"seek",value:value})}
                RowLayout {
                    IsleButton{iconName:"previous";hint:"Previous track";onClicked:Store.send({op:"media",value:"previous"})}
                    IsleButton{iconName:Store.state.media.status==="Playing"?"pause":"play";hint:"Play / pause";selected:true;onClicked:Store.send({op:"media",value:"play-pause"})}
                    IsleButton{iconName:"next";hint:"Next track";onClicked:Store.send({op:"media",value:"next"})}
                }
            }
        }
    }
    Component {
        id:controlsCard
        ColumnLayout {
            RowLayout {
                IsleButton{iconName:"network";hint:"Toggle Wi-Fi";Layout.fillWidth:true;selected:!!Store.state.wifi;enabled:!!Store.state.networkAvailable;onClicked:Store.send({op:"wifi",value:!Store.state.wifi})}
                IsleButton{iconName:"bluetooth";hint:"Toggle Bluetooth";selected:!!Store.state.bluetooth;enabled:!!Store.state.bluetoothAvailable;onClicked:Store.send({op:"bluetooth",value:!Store.state.bluetooth})}
            }
            IsleButton{iconName:"cpu";text:Store.config.gaming.enabled?"Game mode on":"Game mode";showText:true;selected:Store.config.gaming.enabled;Layout.fillWidth:true;onClicked:Store.send({op:"game-mode"})}
            Range {Layout.fillWidth:true;from:0;to:1;value:Store.state.volume;enabled:!!Store.state.audioAvailable;onMoved:Store.send({op:"volume",value:value});Accessible.name:"Volume"}
            IsleButton{iconName:"settings";hint:"Sound settings";Layout.fillWidth:true;subtle:true;onClicked:Store.open("sound")}
        }
    }
}
