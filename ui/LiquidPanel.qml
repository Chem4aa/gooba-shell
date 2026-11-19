import QtQuick
Item {
 id:root
 default property alias content:body.data
 property alias surface:surface
 property bool opened:false
 property bool animateProgress:true
 property real progress:opened?1:0
 property real sourceX:width/2
 property real sourceY:0
 property color color:Qt.alpha(Store.colors.background,.97)
 property real cornerRadius:20
 readonly property bool animating:progress>0 && progress<1
 readonly property real bloom:smooth((progress-.12)/.88)
 readonly property real contentOpacity:smooth((progress-.45)/.55)
 function smooth(t){t=Math.max(0,Math.min(1,t));return t*t*(3-2*t);}
 Behavior on progress{enabled:root.animateProgress;NumberAnimation{duration:Store.motion?Math.round(Store.motion*1.8):0;easing.type:Easing.InOutCubic}}
 enabled:opened && progress>.85
 Rectangle {
  id:surface
  readonly property real wobble:Math.sin(root.bloom*Math.PI*3)*Math.sin(root.bloom*Math.PI)
  width:Math.max(1,(54+(root.width-54)*root.bloom)*(1+.045*wobble))
  height:Math.max(1,(54+(root.height-54)*root.bloom)*(1-.055*wobble))
  x:root.sourceX*(1-root.bloom)+(root.width/2)*root.bloom-width/2
  y:root.sourceY*(1-root.bloom)+(root.height/2)*root.bloom-height/2
  radius:27*(1-root.bloom)+root.cornerRadius*root.bloom
  opacity:root.smooth(root.progress/.18)
  color:root.color;border.color:Store.colors.border;border.width:1;clip:true
  Item{id:body;width:root.width;height:root.height;anchors.centerIn:parent;opacity:root.contentOpacity}
 }
}
