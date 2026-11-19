import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    readonly property var info:Store.annotation || ({url:"",path:"",width:1,height:1})
    property string tool:"pen"
    property color ink:Store.accent
    property int penWidth:6
    property var strokes:[]
    property var drawing:null
    readonly property bool saving:Store.annotationSaving
    spacing:12
    RowLayout {
        IsleText{text:"Annotate screenshot";font.pixelSize:23;Layout.fillWidth:true}
        IsleButton{text:"Undo";enabled:root.strokes.length>0;onClicked:{root.strokes=root.strokes.slice(0,-1);canvas.requestPaint()}}
        IsleButton{text:"Save copy & copy";selected:true;enabled:!root.saving;onClicked:{Store.annotationSaving=true;Store.send({op:"annotation-save",value:root.info.path,strokes:root.strokes})}}
        IsleButton{iconName:"close";onClicked:Store.annotation=null}
    }
    RowLayout {
        Repeater{model:["pen","highlighter","arrow","rectangle","text"];delegate:IsleButton{required property string modelData;text:Store.pretty(modelData);selected:root.tool===modelData;onClicked:root.tool=modelData}}
        Repeater{model:[Store.accent,"#ff5252","#ffd166","#ffffff","#15151c"];delegate:Rectangle{required property color modelData;width:24;height:24;radius:12;color:modelData;border.color:root.ink===modelData?Store.ink:Store.colors.border;border.width:root.ink===modelData?3:1;MouseArea{anchors.fill:parent;onClicked:root.ink=parent.modelData}}}
        IsleCombo{model:["Thin","Medium","Thick"];currentIndex:1;onActivated:root.penWidth=[3,6,12][currentIndex];palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card}
    }
    RowLayout {
        IsleText{text:"Custom color";color:Store.muted}
        IsleButton{id:colorButton;text:"Choose color";iconName:"wallpaper";showText:true;onClicked:colorPopup.open()}
        Rectangle{width:28;height:28;radius:8;color:root.ink;border.color:Store.colors.border}
        IsleText{text:root.tool==="highlighter"?"Translucent marker · 30% opacity":"";color:Store.muted;Layout.fillWidth:true}
    }
    Popup{
        id:colorPopup;parent:Overlay.overlay;anchors.centerIn:parent;width:280;padding:20;modal:true;focus:true
        background:Rectangle{radius:20;color:Store.colors.background;border.color:Store.colors.border}
        onOpened:wheel.setColor(root.ink)
        contentItem:ColumnLayout{spacing:12
            IsleText{text:"Pick a color";font.pixelSize:20;font.bold:true}
            ColorWheel{id:wheel;Layout.fillWidth:true;onPicked:color=>root.ink=color}
            IsleButton{text:"Done";showText:true;Layout.fillWidth:true;onClicked:colorPopup.close()}
        }
    }
    Field{id:label;visible:root.tool==="text";Layout.fillWidth:true;placeholderText:"Annotation text — then click the screenshot"}
    Item {
        id:area;Layout.fillWidth:true;Layout.fillHeight:true
        Item {
            id:paper;anchors.centerIn:parent
            width:Math.min(area.width,area.height*root.info.width/root.info.height)
            height:width*root.info.height/root.info.width
            Image{anchors.fill:parent;source:root.info.url;fillMode:Image.Stretch}
            Canvas {
                id:canvas;anchors.fill:parent
                onWidthChanged:requestPaint()
                onHeightChanged:requestPaint()
                onPaint:{
                    let ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
                    ctx.scale(width/root.info.width,height/root.info.height);
                    let all=root.strokes.slice();if(root.drawing)all.push(root.drawing);
                    for(let s of all){
                        let pts=s.points;if(!pts.length)continue;
                        let a={x:pts[0].x*root.info.width,y:pts[0].y*root.info.height};let end=pts[pts.length-1];let b={x:end.x*root.info.width,y:end.y*root.info.height};
                        ctx.globalAlpha=s.tool==="highlighter"?.3:1;
                        ctx.strokeStyle=s.color;ctx.fillStyle=s.color;ctx.lineWidth=s.width;ctx.lineCap="round";ctx.lineJoin="round";
                        ctx.beginPath();
                        if(s.tool==="pen" || s.tool==="highlighter"){ctx.moveTo(a.x,a.y);for(let p of pts)ctx.lineTo(p.x*root.info.width,p.y*root.info.height);ctx.stroke();}
                        else if(s.tool==="rectangle")ctx.strokeRect(Math.min(a.x,b.x),Math.min(a.y,b.y),Math.abs(b.x-a.x),Math.abs(b.y-a.y));
                        else if(s.tool==="arrow"){
                            ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);let angle=Math.atan2(b.y-a.y,b.x-a.x);let size=Math.max(18,s.width*4);
                            for(let offset of [-.5,.5]){ctx.moveTo(b.x,b.y);ctx.lineTo(b.x-size*Math.cos(angle+offset),b.y-size*Math.sin(angle+offset));}ctx.stroke();
                        }else if(s.tool==="text"){ctx.font=Math.max(16,s.width*5)+"px DejaVu Sans";ctx.textBaseline="top";ctx.fillText(s.text,a.x,a.y);}
                    }
                }
            }
            MouseArea {
                anchors.fill:parent;cursorShape:Qt.CrossCursor
                function point(mouse){return {x:Math.max(0,Math.min(1,mouse.x/width)),y:Math.max(0,Math.min(1,mouse.y/height))};}
                onPressed:mouse=>{
                    root.drawing={tool:root.tool,color:root.ink.toString(),width:root.tool==="highlighter"?root.penWidth*4:root.penWidth,points:[point(mouse)],text:label.text};canvas.requestPaint();
                }
                onPositionChanged:mouse=>{if(pressed && root.drawing){if(root.tool==="pen" || root.tool==="highlighter")root.drawing.points.push(point(mouse));else root.drawing.points=[root.drawing.points[0],point(mouse)];canvas.requestPaint();}}
                onReleased:mouse=>{if(root.drawing){root.strokes=root.strokes.concat([root.drawing]);root.drawing=null;canvas.requestPaint();}}
                onCanceled:{root.drawing=null;canvas.requestPaint()}
            }
        }
    }
    IsleText{text:Store.message || "Your original screenshot is preserved. Saved copies keep the original resolution.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}

}
