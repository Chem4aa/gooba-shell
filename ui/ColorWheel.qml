import QtQuick
import QtQuick.Layouts
ColumnLayout {
 id:root
 property real hue:0
 property real saturation:1
 property real value:1
 readonly property color selectedColor:Qt.hsva(hue,saturation,value,1)
 signal picked(color color)
 function setColor(c){let hi=Math.max(c.r,c.g,c.b),lo=Math.min(c.r,c.g,c.b),d=hi-lo;value=hi;saturation=hi?d/hi:0;if(d){let h=hi===c.r?(c.g-c.b)/d:hi===c.g?2+(c.b-c.r)/d:4+(c.r-c.g)/d;hue=((h/6)%1+1)%1;}}
 function choose(x,y){let dx=x-disc.width/2,dy=y-disc.height/2;hue=(Math.atan2(dy,dx)/ (2*Math.PI)+1)%1;saturation=Math.min(1,Math.sqrt(dx*dx+dy*dy)/(disc.width/2-5));picked(selectedColor);}
 spacing:12
 Item{
  id:disc;Layout.alignment:Qt.AlignHCenter;implicitWidth:220;implicitHeight:220;activeFocusOnTab:true
  Accessible.role:Accessible.Slider;Accessible.name:"Color wheel. Left and right change hue; up and down change saturation."
  Keys.onPressed:event=>{if(event.key===Qt.Key_Left)root.hue=(root.hue+.99)%1;else if(event.key===Qt.Key_Right)root.hue=(root.hue+.01)%1;else if(event.key===Qt.Key_Up)root.saturation=Math.min(1,root.saturation+.025);else if(event.key===Qt.Key_Down)root.saturation=Math.max(0,root.saturation-.025);else return;root.picked(root.selectedColor);event.accepted=true;}
  Canvas{anchors.fill:parent;onPaint:{
   let ctx=getContext("2d"),r=width/2-5,c=width/2;ctx.reset();ctx.clearRect(0,0,width,height);
   for(let i=0;i<180;i++){let a=i*Math.PI/90,b=(i+1.2)*Math.PI/90;let g=ctx.createRadialGradient(c,c,0,c,c,r);g.addColorStop(0,"white");g.addColorStop(1,Qt.hsva(i/180,1,1,1).toString());ctx.fillStyle=g;ctx.beginPath();ctx.moveTo(c,c);ctx.arc(c,c,r,a,b);ctx.closePath();ctx.fill();}
  }}
  Rectangle{width:14;height:14;radius:7;color:root.selectedColor;border.color:"#15151c";border.width:2;x:disc.width/2+Math.cos(root.hue*Math.PI*2)*root.saturation*(disc.width/2-5)-7;y:disc.height/2+Math.sin(root.hue*Math.PI*2)*root.saturation*(disc.height/2-5)-7
   Rectangle{anchors.fill:parent;anchors.margins:-2;radius:9;color:"transparent";border.color:"white";border.width:2}
  }
  MouseArea{anchors.fill:parent;cursorShape:Qt.CrossCursor;onPressed:mouse=>{disc.forceActiveFocus();root.choose(mouse.x,mouse.y)};onPositionChanged:mouse=>{if(pressed)root.choose(mouse.x,mouse.y)}}
 }
 IsleText{text:"Brightness";color:Store.muted;font.pixelSize:12}
 Range{Layout.fillWidth:true;from:0;to:1;stepSize:.01;value:root.value;onMoved:{root.value=value;root.picked(root.selectedColor)}
  background:Rectangle{implicitHeight:8;radius:4;y:parent.height/2-height/2;height:8;width:parent.width;gradient:Gradient{orientation:Gradient.Horizontal;GradientStop{position:0;color:"black"}GradientStop{position:1;color:Qt.hsva(root.hue,root.saturation,1,1)}}}
 }
 Rectangle{Layout.fillWidth:true;implicitHeight:28;radius:8;color:root.selectedColor;border.color:Store.colors.border}
}
