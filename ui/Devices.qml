import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
    id:root
    clip:true;contentWidth:availableWidth
    ColumnLayout {
        width:root.availableWidth;spacing:12
        RowLayout {
            IsleText{text:"Connections";font.pixelSize:20;Layout.fillWidth:true}
            IsleButton{iconName:"network";text:"Refresh";showText:true;onClicked:Store.send({op:"devices"})}
        }
        IsleText{text:"Brightness";visible:Store.state.brightness>=0;font.pixelSize:20}
        Range{visible:Store.state.brightness>=0;Layout.fillWidth:true;from:1;to:100;stepSize:1;value:Store.state.brightness;onPressedChanged:if(!pressed)Store.send({op:"brightness",value:value})}
        RowLayout{
            IsleText{text:"Wi-Fi";font.pixelSize:20;Layout.fillWidth:true}
            IsleButton{iconName:"network";text:Store.state.wifi?"On":"Off";showText:true;selected:Store.state.wifi;onClicked:Store.send({op:"wifi",value:!Store.state.wifi})}
        }
        Field{id:password;Layout.fillWidth:true;placeholderText:"Password for selected secured network (never saved)";echoMode:TextInput.Password}
        Repeater {
            model:Store.devices.wifi
            delegate:IsleButton{required property var modelData;text:modelData.ssid+"   "+modelData.signal+"%   "+modelData.security;Layout.fillWidth:true;onClicked:{Store.send({op:"wifi-connect",value:modelData.ssid,password:password.text});password.clear()}}
        }
        RowLayout{IsleText{text:"Bluetooth";font.pixelSize:20;Layout.fillWidth:true}IsleButton{iconName:"bluetooth";text:Store.state.bluetooth?"On":"Off";showText:true;selected:Store.state.bluetooth;onClicked:Store.send({op:"bluetooth",value:!Store.state.bluetooth})}IsleButton{text:"Scan 12s";onClicked:Store.send({op:"bt-scan"})}}
        IsleText{text:"Scan, then refresh devices. Pair first, then connect.";color:Store.muted;Layout.fillWidth:true}
        Repeater {
            model:Store.devices.bluetooth
            delegate:RowLayout {
                required property var modelData
                IsleText{text:modelData.name;Layout.fillWidth:true}
                IsleButton{text:"Pair";onClicked:Store.send({op:"bt-connect",action:"pair",value:modelData.address})}
                IsleButton{text:"Connect";onClicked:Store.send({op:"bt-connect",action:"connect",value:modelData.address})}
                IsleButton{text:"Disconnect";onClicked:Store.send({op:"bt-connect",action:"disconnect",value:modelData.address})}
            }
        }
    }
}
