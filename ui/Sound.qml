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
            IsleText{text:"Audio";font.pixelSize:20;Layout.fillWidth:true}
            IsleButton{iconName:"volume";text:"Refresh";showText:true;onClicked:Store.send({op:"audio-refresh"})}
        }
        Repeater {
            model:[{direction:"output",title:"Output",icon:"volume"},{direction:"input",title:"Microphone",icon:"microphone"}]
            delegate:ColumnLayout {
                id:section
                required property var modelData
                readonly property bool output:modelData.direction==="output"
                readonly property var devices:Store.devices.audio.filter(d=>d.direction===modelData.direction)
                Layout.fillWidth:true;spacing:8
                RowLayout {
                    IsleIcon{name:section.modelData.icon;color:Store.accent;Layout.preferredWidth:22;Layout.preferredHeight:22}
                    IsleText{text:section.modelData.title;Layout.fillWidth:true}
                    IsleButton{iconName:section.modelData.icon;text:(section.output?Store.state.muted:Store.state.micMuted)?"Unmute":"Mute";showText:true;selected:section.output?!!Store.state.muted:!!Store.state.micMuted;enabled:section.output?!!Store.state.audioAvailable:!!Store.state.micAvailable;onClicked:Store.send({op:section.output?"mute":"mic"})}
                }
                RowLayout {
                    Range{Layout.fillWidth:true;from:0;to:1;value:(section.output?Store.state.volume:Store.state.micVolume) || 0;enabled:section.output?!!Store.state.audioAvailable:!!Store.state.micAvailable;onPressedChanged:{Store.audioDragging=pressed;if(!pressed)Store.send({op:section.output?"volume":"mic-volume",value:value})}Accessible.name:section.output?"Output volume":"Microphone volume"}
                    IsleText{text:Math.round(((section.output?Store.state.volume:Store.state.micVolume) || 0)*100)+"%";Layout.preferredWidth:44}
                }
                IsleCombo {
                    Layout.fillWidth:true;model:section.devices;textRole:"name";enabled:section.devices.length>0
                    currentIndex:section.devices.findIndex(d=>d.default)
                    displayText:count===0?"No device available":currentText
                    onActivated:Store.send({op:"audio-default",value:section.devices[currentIndex].id})
                    palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent
                }
                // Output apps sit directly below the output device selector.
                ColumnLayout {
                    visible:section.output;Layout.fillWidth:true;spacing:10
                    IsleText{text:"Application volumes";font.pixelSize:16;color:Store.accent}
                    Repeater {
                        model:section.output?Store.audioStreams:[]
                        delegate:ColumnLayout {
                            required property var modelData
                            id:stream;Layout.fillWidth:true;spacing:4
                            RowLayout {
                                IsleButton{iconName:"volume";iconSource:Store.themedIcon(stream.modelData.icon);hint:stream.modelData.name;selected:stream.modelData.muted;onClicked:Store.send({op:"stream-mute",id:stream.modelData.id,serial:stream.modelData.serial})}
                                IsleText{text:stream.modelData.name;Layout.fillWidth:true;elide:Text.ElideRight}
                                IsleText{text:Math.round(stream.modelData.volume*100)+"%";color:Store.muted}
                            }
                            Range{Layout.fillWidth:true;from:0;to:1;value:stream.modelData.volume;Accessible.name:stream.modelData.name+" volume";onPressedChanged:{Store.audioDragging=pressed;if(!pressed)Store.send({op:"stream-volume",id:stream.modelData.id,serial:stream.modelData.serial,value:value})}}
                        }
                    }
                    IsleText{text:Store.audioError || "No apps are playing audio.";visible:Store.audioError!=="" || Store.audioStreams.length===0;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
                    Rectangle{height:1;Layout.fillWidth:true;color:Store.colors.border}
                }
            }
        }
    }
    Component.onDestruction:Store.audioDragging=false
}
