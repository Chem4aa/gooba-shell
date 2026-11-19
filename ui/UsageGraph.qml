import QtQuick
Item {
 id:root
 property var samples:[]
 property string metric:"cpu"
 property string gpu:""
 property color lineColor:Store.accent
 readonly property bool hasData:samples.some(p=>value(p)!==null)
 function value(p){let n=gpu?(p.gpus || {})[gpu]:p[metric];return typeof n==="number"&&isFinite(n)?n:null;}
 onSamplesChanged:chart.requestPaint()
 onLineColorChanged:chart.requestPaint()
 Canvas{
  id:chart;anchors.fill:parent;antialiasing:true
  onWidthChanged:requestPaint();onHeightChanged:requestPaint()
  onPaint:{
   let c=getContext("2d");c.reset();let w=width,h=height-2;
   c.strokeStyle=Qt.alpha(root.lineColor,.14);c.lineWidth=1;
   for(let v of [0,.5,1]){c.beginPath();c.moveTo(0,1+h*v);c.lineTo(w,1+h*v);c.stroke();}
   if(!root.samples.length)return;
   let end=root.samples[root.samples.length-1].time,previous=null;
   c.strokeStyle=root.lineColor;c.lineWidth=2.5;c.lineJoin="round";c.lineCap="round";
   for(let p of root.samples){let value=root.value(p);if(p.time<end-60||value===null){previous=null;continue;}
    let x=w*(p.time-end+60)/60,y=1+h*(1-Math.max(0,Math.min(100,value))/100);
    if(previous && p.time-previous.time<=3){c.beginPath();c.moveTo(previous.x,previous.y);c.lineTo(x,y);c.stroke();}
    else {c.beginPath();c.arc(x,y,1.5,0,Math.PI*2);c.fillStyle=root.lineColor;c.fill();}
    previous={x:x,y:y,time:p.time};
   }
  }
 }
 IsleText{anchors.centerIn:parent;visible:!root.hasData;text:"Waiting for telemetry";color:Store.muted;font.pixelSize:11}
}
