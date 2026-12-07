import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import Quickshell
ScrollView {
    id:root
    clip:true;contentWidth:availableWidth
    Component.onCompleted:Store.send({op:"audio-refresh"})
    ColumnLayout {
        width:root.availableWidth;spacing:14
        RowLayout {
            IsleText{text:"Audio";font.pixelSize:18;font.bold:true;Layout.fillWidth:true}
            IsleButton{iconName:"reboot";subtle:true;hint:"Refresh audio";onClicked:Store.send({op:"audio-refresh"})}
        }
        Repeater {
            model:[{direction:"output",title:"Output",icon:"volume"},{direction:"input",title:"Microphone",icon:"microphone"}]
            delegate:Tile {
                id:sectionTile
                required property var modelData
                readonly property bool output:modelData.direction==="output"
                readonly property var devices:Store.devices.audio.filter(d=>d.direction===modelData.direction)
                Layout.fillWidth:true
                implicitHeight:section.implicitHeight+(Store.slimeTheme?24:0)
                color:Store.slimeTheme?Qt.alpha(Store.colors.card,0.72):"transparent"
                border.width:Store.slimeTheme && Store.config.appearance.border?1:0
                ColumnLayout {
                    id:section
                    anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:Store.slimeTheme?12:0
                    spacing:8
                    RowLayout {
                        IsleIcon{name:sectionTile.modelData.icon;color:Store.accent;Layout.preferredWidth:22;Layout.preferredHeight:22}
                        IsleText{text:sectionTile.modelData.title;font.bold:Store.slimeTheme;Layout.fillWidth:true}
                        IsleButton{iconName:sectionTile.modelData.icon;subtle:!(sectionTile.output?!!Store.state.muted:!!Store.state.micMuted);selected:sectionTile.output?!!Store.state.muted:!!Store.state.micMuted;enabled:sectionTile.output?!!Store.state.audioAvailable:!!Store.state.micAvailable;hint:(sectionTile.output?Store.state.muted:Store.state.micMuted)?"Unmute":"Mute";onClicked:Store.send({op:sectionTile.output?"mute":"mic"})}
                    }
                    RowLayout {
                        Range{Layout.fillWidth:true;from:0;to:1;value:(sectionTile.output?Store.state.volume:Store.state.micVolume) || 0;enabled:sectionTile.output?!!Store.state.audioAvailable:!!Store.state.micAvailable;onPressedChanged:{Store.audioDragging=pressed;if(!pressed)Store.send({op:sectionTile.output?"volume":"mic-volume",value:value})}Accessible.name:sectionTile.output?"Output volume":"Microphone volume"}
                        IsleText{text:Math.round(((sectionTile.output?Store.state.volume:Store.state.micVolume) || 0)*100)+"%";Layout.preferredWidth:44;horizontalAlignment:Text.AlignRight;color:Store.muted}
                    }
                    IsleCombo {
                        Layout.fillWidth:true;model:sectionTile.devices;textRole:"name";enabled:sectionTile.devices.length>0
                        currentIndex:sectionTile.devices.findIndex(d=>d.default)
                        displayText:count===0?"No device available":currentText
                        onActivated:Store.send({op:"audio-default",value:sectionTile.devices[currentIndex].id})
                        palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent
                    }
                    // Output apps sit directly below the output device selector.
                    ColumnLayout {
                        visible:sectionTile.output;Layout.fillWidth:true;spacing:10
                        IsleText{text:"Application volumes";font.pixelSize:Store.slimeTheme?13:16;font.bold:Store.slimeTheme;color:Store.accent}
                        Repeater {
                            model:sectionTile.output?Store.audioStreams:[]
                            delegate:ColumnLayout {
                                required property var modelData
                                id:stream;Layout.fillWidth:true;spacing:4
                                RowLayout {
                                    IsleButton{iconName:"volume";iconSource:Store.themedIcon(stream.modelData.icon);hint:stream.modelData.name;selected:stream.modelData.muted;subtle:Store.slimeTheme && !stream.modelData.muted;onClicked:Store.send({op:"stream-mute",id:stream.modelData.id,serial:stream.modelData.serial})}
                                    IsleText{text:stream.modelData.name;Layout.fillWidth:true;elide:Text.ElideRight}
                                    IsleText{text:Math.round(stream.modelData.volume*100)+"%";color:Store.muted}
                                }
                                Range{Layout.fillWidth:true;from:0;to:1;value:stream.modelData.volume;Accessible.name:stream.modelData.name+" volume";onPressedChanged:{Store.audioDragging=pressed;if(!pressed)Store.send({op:"stream-volume",id:stream.modelData.id,serial:stream.modelData.serial,value:value})}}
                            }
                        }
                        IsleText{text:Store.audioError || "No apps are playing audio.";visible:Store.audioError!=="" || Store.audioStreams.length===0;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
                        Rectangle{visible:!Store.slimeTheme;height:1;Layout.fillWidth:true;color:Store.colors.border}
                    }
                }
            }
        }
    }
    Component.onDestruction:Store.audioDragging=false
}
