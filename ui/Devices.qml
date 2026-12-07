import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
    id:root
    clip:true;contentWidth:availableWidth
    ColumnLayout {
        width:root.availableWidth;spacing:12
        RowLayout {
            IsleText{text:"Connections";font.pixelSize:18;font.bold:true;Layout.fillWidth:true}
            IsleButton{iconName:"reboot";subtle:true;hint:"Refresh devices";onClicked:Store.send({op:"devices"})}
        }
        IsleText{text:"Brightness";visible:Store.state.brightness>=0;font.pixelSize:16;font.bold:true}
        Range{visible:Store.state.brightness>=0;Layout.fillWidth:true;from:1;to:100;stepSize:1;value:Store.state.brightness;onPressedChanged:if(!pressed)Store.send({op:"brightness",value:value})}
        RowLayout{
            IsleText{text:"Wi-Fi";font.pixelSize:16;font.bold:true;Layout.fillWidth:true}
            IsleButton{iconName:"network";selected:Store.state.wifi;subtle:!Store.state.wifi;hint:Store.state.wifi?"Wi-Fi: On":"Wi-Fi: Off";onClicked:Store.send({op:"wifi",value:!Store.state.wifi})}
        }
        Field{id:password;visible:Store.devices.wifi.length>0;Layout.fillWidth:true;placeholderText:"Wi-Fi password…";echoMode:TextInput.Password}
        Repeater {
            model:Store.devices.wifi
            delegate:IsleButton{required property var modelData;text:modelData.ssid+" · "+modelData.signal+"%"+(modelData.security?" · "+modelData.security:"");Layout.fillWidth:true;alignLeft:true;onClicked:{Store.send({op:"wifi-connect",value:modelData.ssid,password:password.text});password.clear()}}
        }
        RowLayout{
            IsleText{text:"Bluetooth";font.pixelSize:16;font.bold:true;Layout.fillWidth:true}
            IsleButton{iconName:"search";subtle:true;hint:"Scan Bluetooth (12s)";onClicked:Store.send({op:"bt-scan"})}
            IsleButton{iconName:"bluetooth";selected:Store.state.bluetooth;subtle:!Store.state.bluetooth;hint:Store.state.bluetooth?"Bluetooth: On":"Bluetooth: Off";onClicked:Store.send({op:"bluetooth",value:!Store.state.bluetooth})}
        }
        Repeater {
            model:Store.devices.bluetooth
            delegate:RowLayout {
                required property var modelData
                IsleText{text:modelData.name;Layout.fillWidth:true;elide:Text.ElideRight}
                IsleButton{text:"Pair";subtle:true;onClicked:Store.send({op:"bt-connect",action:"pair",value:modelData.address})}
                IsleButton{text:"Connect";onClicked:Store.send({op:"bt-connect",action:"connect",value:modelData.address})}
                IsleButton{iconName:"close";subtle:true;hint:"Disconnect";onClicked:Store.send({op:"bt-connect",action:"disconnect",value:modelData.address})}
            }
        }
    }
}
