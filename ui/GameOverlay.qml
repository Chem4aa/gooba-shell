import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
PanelWindow {
 id:root
 required property var modelData
 screen:modelData
 readonly property bool requested:Store.gameOpen && modelData.name===Store.dashboardMonitor
 property real phase:requested?1:0
 Behavior on phase{NumberAnimation{duration:Store.motion?Math.round(Store.motion*1.8):0;easing.type:Easing.InOutCubic}}
 visible:requested || phase>0
 anchors{left:true;right:true;top:true;bottom:true}
 color:"transparent";exclusionMode:ExclusionMode.Ignore
 WlrLayershell.layer:WlrLayer.Overlay
 WlrLayershell.namespace:"gooba-game-overlay"
 WlrLayershell.keyboardFocus:WlrKeyboardFocus.OnDemand
 HyprlandFocusGrab{active:root.requested;windows:[root];onCleared:if(root.visible && Store.gameOpen)Store.close()}
 Rectangle{anchors.fill:parent;color:"#66000000";opacity:root.phase}
 MouseArea{anchors.fill:parent;onClicked:Store.close()}
 Item{focus:root.visible;Keys.onEscapePressed:Store.close()}
 LiquidPanel {
  id:capture;opened:root.requested;animateProgress:false;progress:root.phase;anchors.top:parent.top;anchors.topMargin:24;anchors.horizontalCenter:parent.horizontalCenter
  width:Math.min(parent.width-48,1050);height:130;color:Qt.alpha(Store.colors.background,.97)
  MouseArea{anchors.fill:parent}
  CaptureBar{anchors.fill:parent;anchors.margins:16}
 }
 LiquidPanel {
  id:mixer;opened:root.requested;animateProgress:false;progress:Math.max(0,(root.phase-.15)/.85);sourceX:root.width/2-x;sourceY:capture.height/2-y
  anchors.left:parent.left;anchors.leftMargin:24;anchors.top:capture.bottom;anchors.topMargin:18
  width:Math.min(340,parent.width*.28);height:Math.min(650,parent.height-capture.height-80);color:Qt.alpha(Store.colors.background,.97)
  MouseArea{anchors.fill:parent}
  ColumnLayout{anchors.fill:parent;anchors.margins:18;spacing:12
   IsleText{text:"Audio mixer";font.pixelSize:22;color:Store.accent}
   Loader{Layout.fillWidth:true;Layout.fillHeight:true;active:root.visible;source:"Sound.qml"}
  }
 }
 LiquidPanel {
  opened:root.requested;animateProgress:false;progress:Math.max(0,(root.phase-.15)/.85);sourceX:root.width/2-x;sourceY:capture.height/2-y
  anchors.right:parent.right;anchors.rightMargin:24;anchors.top:capture.bottom;anchors.topMargin:18
  width:Math.min(300,parent.width*.27);height:Math.min(420,parent.height-capture.height-80);color:Qt.alpha(Store.colors.background,.97)
  MouseArea{anchors.fill:parent}
  SocialPanel{anchors.fill:parent;anchors.margins:18}
 }
}
