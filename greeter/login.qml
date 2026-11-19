//@ pragma UseQApplication
import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
ShellRoot {
 id:root
 property var theme:({accent:"#b9a0f7",background:"#171820",card:"#22232f",text:"#f2eff9",muted:"#aaa6bb",user:"gooba",avatar:false})
 property string message:"Welcome back"
 property bool waiting:false
 property bool echo:false
 property string username:theme.user
 property string session:"Hyprland"
 FileView{id:themeFile;path:Qt.resolvedUrl("theme.json").toString().replace("file://","");onLoaded:{try{root.theme=JSON.parse(text())}catch(e){}}}
 Connections {
  target:Greetd
  function onAuthMessage(message,error,responseRequired,echoResponse){root.message=message;root.waiting=responseRequired;root.echo=echoResponse;}
  function onAuthFailure(message){root.message=message || "Sign-in failed. Try again.";root.waiting=false;Greetd.cancelSession()}
  function onError(error){root.message=error;root.waiting=false;Greetd.cancelSession()}
  function onReadyToLaunch(){root.waiting=false;Greetd.launch(root.session==="Hyprland"?["/usr/bin/Hyprland"]:["/usr/bin/niri"])}
 }
 Variants {
  model:Quickshell.screens
  PanelWindow {
   required property var modelData
   screen:modelData;anchors{top:true;bottom:true;left:true;right:true}
   color:root.theme.background
   WlrLayershell.layer:WlrLayer.Overlay
   WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive
   Rectangle{width:parent.width*.7;height:width;radius:width/2;x:-width*.4;y:-height*.4;color:Qt.alpha(root.theme.accent,.08)}
   Rectangle{width:parent.width*.5;height:width;radius:width/2;anchors.right:parent.right;anchors.bottom:parent.bottom;color:Qt.alpha(root.theme.accent,.05)}
   Rectangle {
    anchors.centerIn:parent;width:430;height:560;radius:32;color:root.theme.card;border.color:Qt.alpha(root.theme.accent,.35)
    ColumnLayout {
     anchors.fill:parent;anchors.margins:38;spacing:18
     Label{text:"GOOBA SHELL";font.pixelSize:12;font.letterSpacing:4;color:root.theme.accent;Layout.alignment:Qt.AlignHCenter}
     Rectangle{width:128;height:128;radius:64;color:root.theme.card;Layout.alignment:Qt.AlignHCenter;clip:true
      Image{anchors.fill:parent;anchors.margins:3;sourceSize:Qt.size(Math.ceil(width*Screen.devicePixelRatio),Math.ceil(height*Screen.devicePixelRatio));source:root.theme.avatar?Qt.resolvedUrl("avatar.png"):"";fillMode:Image.PreserveAspectCrop}
      Rectangle{anchors.fill:parent;radius:64;color:"transparent";border.width:2;border.color:root.theme.accent}
      Label{anchors.centerIn:parent;visible:!root.theme.avatar;text:root.username.charAt(0).toUpperCase();font.pixelSize:54;color:root.theme.accent}
     }
     Label{text:"Your space awaits";font.pixelSize:28;color:root.theme.text;Layout.alignment:Qt.AlignHCenter}
     TextField{id:user;text:root.username;onTextEdited:root.username=text;enabled:Greetd.state===GreetdState.Inactive;placeholderText:"Username";Layout.fillWidth:true;color:root.theme.text;implicitHeight:44;leftPadding:12;background:Rectangle{radius:12;color:root.theme.background;border.color:root.theme.accent}}
     Label{text:root.message;color:root.theme.muted;wrapMode:Text.WordWrap;Layout.fillWidth:true}
     TextField{id:response;visible:root.waiting;Layout.fillWidth:true;color:root.theme.text;implicitHeight:48;leftPadding:12;echoMode:root.echo?TextInput.Normal:TextInput.Password;onVisibleChanged:if(visible)forceActiveFocus();onAccepted:submit.clicked();background:Rectangle{radius:12;color:root.theme.background;border.color:root.theme.accent}}
     RowLayout{Layout.fillWidth:true
      Repeater{model:["Hyprland","Niri"];delegate:Button{required property string modelData;text:modelData;Layout.fillWidth:true;onClicked:root.session=modelData;contentItem:Text{text:parent.text;color:root.theme.text;horizontalAlignment:Text.AlignHCenter}background:Rectangle{radius:10;color:root.session===parent.text?Qt.alpha(root.theme.accent,.3):root.theme.background}}}
     }
     Button{id:submit;text:root.waiting?"Unlock session":"Sign in";Layout.fillWidth:true;implicitHeight:48;enabled:Greetd.available && (root.waiting || Greetd.state===GreetdState.Inactive);onClicked:{if(root.waiting){let value=response.text;response.clear();root.waiting=false;Greetd.respond(value)}else Greetd.createSession(root.username)} contentItem:Text{text:submit.text;color:root.theme.background;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;font.bold:true}background:Rectangle{radius:16;color:root.theme.accent}}
     Button{text:"Cancel";visible:Greetd.state===GreetdState.Authenticating;onClicked:{response.clear();root.waiting=false;Greetd.cancelSession()}}
     Label{text:"Preview only — greetd is not connected";visible:!Greetd.available;color:root.theme.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
    }
   }
  }
 }
}
