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
 Rectangle{anchors.fill:parent;color:Store.slimeTheme?"#78000000":"#66000000";opacity:root.phase}
 MouseArea{anchors.fill:parent;onClicked:Store.close()}
 Item{focus:root.visible;Keys.onEscapePressed:Store.close()}

 // Slime mode: top screen-edge metaball meniscus melting smoothly into the centered Capture Island
 SlimeMeniscus {
  id:topMeniscus
  anchors.fill:parent
  visible:Store.slimeTheme && root.phase>0.02
  edge:"top"
  ax:root.width/2-110
  ay:-12
  aw:220
  ah:20
  ar:10
  bx:capture.x+capture.surface.x
  by:capture.y+capture.surface.y
  bw:capture.surface.width
  bh:capture.surface.height
  br:capture.surface.radius
  neckStrength:Math.min(1,root.phase*1.25)
  neckHalfWidth:52
  surfaceOpacity:Store.surfaceAlpha
  glowIntensity:1.1
 }

 LiquidPanel {
  id:capture;opened:root.requested;animateProgress:false;progress:root.phase
  anchors.top:parent.top;anchors.topMargin:Store.slimeTheme?28:24;anchors.horizontalCenter:parent.horizontalCenter
  width:Store.slimeTheme?Math.min(parent.width-48,700):Math.min(parent.width-48,1120)
  height:captureContents.implicitHeight+32
  cornerRadius:Store.slimeTheme?26:20
  color:topMeniscus.visible?"transparent":Qt.alpha(Store.colors.background,Store.surfaceAlpha)
  hideBorder:topMeniscus.visible
  MouseArea{anchors.fill:parent}
  CaptureBar{id:captureContents;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:16}
 }
 LiquidPanel {
  id:mixer;opened:root.requested;animateProgress:false;progress:Math.max(0,(root.phase-.15)/.85);sourceX:root.width/2-x;sourceY:capture.height/2-y
  anchors.left:parent.left;anchors.leftMargin:24;anchors.top:capture.bottom;anchors.topMargin:18
  width:Math.min(Store.slimeTheme?360:340,parent.width*.28);height:Math.min(650,parent.height-capture.height-80)
  cornerRadius:Store.slimeTheme?24:20
  color:Qt.alpha(Store.colors.background,Store.surfaceAlpha)
  MouseArea{anchors.fill:parent}
  ColumnLayout{anchors.fill:parent;anchors.margins:18;spacing:12
   RowLayout{Layout.fillWidth:true;spacing:8
    IsleIcon{visible:Store.slimeTheme;name:"volume";color:Store.accent;Layout.preferredWidth:18;Layout.preferredHeight:18}
    IsleText{text:"Audio mixer";font.pixelSize:Store.slimeTheme?17:22;font.bold:Store.slimeTheme;color:Store.slimeTheme?Store.ink:Store.accent;Layout.fillWidth:true}
   }
   Loader{Layout.fillWidth:true;Layout.fillHeight:true;active:root.visible;source:"Sound.qml"}
  }
 }
 LiquidPanel {
  opened:root.requested;animateProgress:false;progress:Math.max(0,(root.phase-.15)/.85);sourceX:root.width/2-x;sourceY:capture.height/2-y
  anchors.right:parent.right;anchors.rightMargin:24;anchors.top:capture.bottom;anchors.topMargin:18
  width:Math.min(Store.slimeTheme?310:300,parent.width*.27);height:Math.min(420,parent.height-capture.height-80)
  cornerRadius:Store.slimeTheme?24:20
  color:Qt.alpha(Store.colors.background,Store.surfaceAlpha)
  MouseArea{anchors.fill:parent}
  SocialPanel{anchors.fill:parent;anchors.margins:18}
 }
}