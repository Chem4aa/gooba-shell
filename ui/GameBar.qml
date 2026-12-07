import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    property string tab:"capture"
    Component.onCompleted:Store.send({op:"record-status"})
    RowLayout {
        IsleButton{iconName:"volume";text:"Audio";showText:true;selected:root.tab==="audio";onClicked:root.tab="audio"}
        IsleButton{iconName:"camera";text:"Capture";showText:true;selected:root.tab==="capture";onClicked:root.tab="capture"}
        IsleButton{iconName:"cpu";text:Store.config.gaming.enabled?"Game mode on":"Game mode";showText:true;selected:Store.config.gaming.enabled;onClicked:Store.send({op:"game-mode"})}
    }
    Loader{active:root.tab==="audio";visible:active;Layout.fillWidth:true;Layout.fillHeight:true;source:"Sound.qml"}
    ColumnLayout {
        visible:root.tab==="capture";Layout.fillWidth:true;Layout.fillHeight:true;spacing:14
        IsleText{text:"Capture your desktop";font.pixelSize:22}
        IsleText{text:"Select a monitor to record. System audio is optional; the microphone is not recorded.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
        IsleCombo {
            id:monitor;Layout.fillWidth:true;model:Store.screenNames
            currentIndex:Math.max(0,Store.screenNames.indexOf(Store.dashboardMonitor || Store.activeMonitor()))
            enabled:!Store.recording.active
            palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card;palette.highlight:Store.accent
        }
        CheckBox{id:audio;checked:true;text:"Include system audio";enabled:!Store.recording.active;palette.windowText:Store.ink;palette.highlight:Store.accent}
        RowLayout {
            IsleButton{iconName:Store.recording.active?"stop":"record";text:Store.recording.stopping?"Saving…":Store.recording.active?"Stop and save":"Start recording";showText:true;selected:Store.recording.active;enabled:!Store.replay.active&&!Store.replay.starting&&!Store.recording.stopping && (Store.recording.active || (Store.recording.available && monitor.count>0));onClicked:Store.send(Store.recording.active?{op:"record-stop"}:{op:"record-start",monitor:monitor.currentText,audio:audio.checked})}
            IsleButton{iconName:"camera";text:"Screenshot region";showText:true;onClicked:Store.send({op:"screenshot"})}
        }
        IsleText{text:Store.recording.active?"● Recording · Super+G to return and stop":"Recordings are saved in ~/Videos/Recordings.";color:Store.recording.active?Store.accent:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
        IsleText{text:"GPU Screen Recorder is not installed.";visible:!Store.recording.available;color:Store.muted}
        IsleText{text:Store.recording.path;Layout.fillWidth:true;wrapMode:Text.WrapAnywhere;color:Store.muted}
        IsleText{text:Store.message;visible:text!=="";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.accent}
        ReplayControls{Layout.fillWidth:true;monitor:monitor.currentText}
        Item{Layout.fillHeight:true}
    }
}
