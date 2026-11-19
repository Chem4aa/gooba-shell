import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ScrollView {
    id: root
    clip:true;contentWidth:availableWidth
    property var rows: []
    property int selected: 0
    property bool dirty:false
    property var current: rows.length ? rows[Math.min(selected,rows.length-1)] : null
    property var bounds: extent()
    function dimensions(r) {
        let parts=r.mode.split('@')[0].split('x'),w=Number(parts[0]),h=Number(parts[1]);
        return r.transform%2 ? [h/r.scale,w/r.scale] : [w/r.scale,h/r.scale];
    }
    function extent() {
        let x=0,y=0,right=1920,bottom=1080;
        if(rows.length){x=Infinity;y=Infinity;right=-Infinity;bottom=-Infinity;}
        for(let r of rows){let d=dimensions(r);x=Math.min(x,r.x);y=Math.min(y,r.y);right=Math.max(right,r.x+d[0]);bottom=Math.max(bottom,r.y+d[1]);}
        return {x:x,y:y,w:right-x,h:bottom-y};
    }
    function update(key,value) {
        let copy=JSON.parse(JSON.stringify(rows));copy[selected][key]=value;rows=copy;dirty=true;
    }
    function place(index,x,y) {
        let copy=JSON.parse(JSON.stringify(rows)),r=copy[index],d=dimensions(r),threshold=24/diagram.factor;
        let bestX=threshold,bestY=threshold,sx=x,sy=y;
        for(let i=0;i<copy.length;i++)if(i!==index && copy[i].enabled){
            let o=copy[i],od=dimensions(o);
            for(let edge of [o.x,o.x+od[0],o.x-d[0],o.x+od[0]-d[0]])if(Math.abs(x-edge)<bestX){bestX=Math.abs(x-edge);sx=edge;}
            for(let edge of [o.y,o.y+od[1],o.y-d[1],o.y+od[1]-d[1]])if(Math.abs(y-edge)<bestY){bestY=Math.abs(y-edge);sy=edge;}
        }
        r.x=Math.round(sx);r.y=Math.round(sy);rows=copy;selected=index;dirty=true;
    }
    function resolutions(){return current ? [...new Set(current.modes.map(m=>m.split('@')[0]))] : [];}
    function rates(){return current ? current.modes.filter(m=>m.split('@')[0]===current.mode.split('@')[0]).map(m=>m.split('@')[1]) : [];}
    function ratio(res){let p=res.split('x'),a=Number(p[0]),b=Number(p[1]),x=a,y=b;while(y){let t=y;y=x%y;x=t;}return (a/x)+":"+(b/x);}
    function aspects(){return [...new Set(resolutions().map(r=>ratio(r)))];}
    function chooseResolution(res){let old=current.mode.split('@')[1],choices=current.modes.filter(m=>m.split('@')[0]===res);update('mode',choices.find(m=>m.split('@')[1]===old)||choices[0]);}
    function reload(){rows=JSON.parse(JSON.stringify(Store.displays));selected=Math.min(selected,Math.max(0,rows.length-1));dirty=false;}
    Component.onCompleted:{reload();Store.send({op:'displays-list'});}
    Connections{target:Store;function onDisplaysChanged(){root.reload();}function onDisplayPreviewChanged(){if(!Store.displayPreview)Store.send({op:'displays-list'});}}
    ColumnLayout {
        width:root.availableWidth;spacing:14
        Rectangle {
            id:diagram
            Layout.fillWidth:true;Layout.preferredHeight:300
            radius:16;color:Store.colors.card;border.color:Store.colors.border;clip:true
            property real factor:Math.max(.001,Math.min((width-80)/root.bounds.w,(height-80)/root.bounds.h))
            property real originX:(width-root.bounds.w*factor)/2-root.bounds.x*factor
            property real originY:(height-root.bounds.h*factor)/2-root.bounds.y*factor
            Repeater {
                model:root.rows
                delegate:Rectangle {
                    id:display;required property var modelData;required property int index
                    property var size:root.dimensions(modelData)
                    x:diagram.originX+modelData.x*diagram.factor;y:diagram.originY+modelData.y*diagram.factor
                    width:size[0]*diagram.factor;height:size[1]*diagram.factor
                    radius:8;color:Qt.alpha(Store.accent,modelData.enabled ? .20 : .05)
                    border.color:root.selected===index ? Store.accent : Store.colors.border;border.width:root.selected===index?2:1
                    opacity:modelData.enabled?1:.5
                    Column {anchors.centerIn:parent;width:parent.width-8;spacing:4
                        IsleText{width:parent.width;text:display.modelData.name;horizontalAlignment:Text.AlignHCenter;font.bold:true;font.pixelSize:16;elide:Text.ElideRight}
                        IsleText{width:parent.width;text:Math.round(display.size[0])+" × "+Math.round(display.size[1]);horizontalAlignment:Text.AlignHCenter;font.pixelSize:11;color:Store.muted;elide:Text.ElideRight}
                    }
                    MouseArea {
                        anchors.fill:parent;cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                        enabled:Store.displayPreview===null
                        property point start;property real oldX;property real oldY
                        onPressed:event=>{root.selected=display.index;start=mapToItem(diagram,event.x,event.y);oldX=display.x;oldY=display.y;}
                        onPositionChanged:event=>{if(pressed){let p=mapToItem(diagram,event.x,event.y);display.x=oldX+p.x-start.x;display.y=oldY+p.y-start.y;}}
                        onReleased:{root.place(display.index,(display.x-diagram.originX)/diagram.factor,(display.y-diagram.originY)/diagram.factor);}
                    }
                }
            }
            IsleText{anchors.centerIn:parent;visible:!root.rows.length;text:"No displays loaded";color:Store.muted}
        }
        IsleText{Layout.fillWidth:true;text:"Drag displays to match their physical arrangement. Edges snap together; height follows resolution, scale, and rotation. Positions use desktop pixels.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:12}
        RowLayout {
            Layout.fillWidth:true
            IsleCombo{Layout.fillWidth:true;model:root.rows.map(r=>r.name);currentIndex:root.selected;onActivated:root.selected=currentIndex}
            IsleButton{text:"Refresh";showText:true;enabled:Store.displayPreview===null;onClicked:Store.send({op:'displays-list'})}
        }
        ColumnLayout {
            visible:root.current!==null;enabled:Store.displayPreview===null;Layout.fillWidth:true;spacing:10
            IsleText{Layout.fillWidth:true;text:root.current?root.current.description:'';wrapMode:Text.WordWrap;color:Store.muted}
            GridLayout {
                Layout.fillWidth:true;columns:2;columnSpacing:18;rowSpacing:12
                IsleText{text:"Resolution"}
                IsleCombo{Layout.fillWidth:true;model:root.resolutions();currentIndex:root.current?model.indexOf(root.current.mode.split('@')[0]):-1;onActivated:root.chooseResolution(currentText)}
                IsleText{text:"Aspect ratio"}
                IsleCombo{Layout.fillWidth:true;model:root.aspects();currentIndex:root.current?model.indexOf(root.ratio(root.current.mode.split('@')[0])):-1;onActivated:{let ratio=currentText;root.chooseResolution(root.resolutions().find(r=>root.ratio(r)===ratio));}}
                IsleText{text:"Refresh rate (Hz)"}
                IsleCombo{Layout.fillWidth:true;model:root.rates();currentIndex:root.current?model.indexOf(root.current.mode.split('@')[1]):-1;onActivated:root.update('mode',root.current.mode.split('@')[0]+'@'+currentText)}
                IsleText{text:"Scale"}
                Field{Layout.fillWidth:true;text:root.current?String(root.current.scale):'1';onEditingFinished:{let n=Number(text);if(isFinite(n))root.update('scale',n);}}
                IsleText{text:"Orientation"}
                IsleCombo{Layout.fillWidth:true;model:['Landscape','90° clockwise','180°','270° clockwise','Mirrored','Mirrored 90°','Mirrored 180°','Mirrored 270°'];currentIndex:root.current?root.current.transform:0;onActivated:root.update('transform',currentIndex)}
                IsleText{text:"Position (X, Y)"}
                RowLayout{Layout.fillWidth:true
                    Field{Layout.fillWidth:true;text:root.current?String(root.current.x):'0';onEditingFinished:root.update('x',Number(text))}
                    Field{Layout.fillWidth:true;text:root.current?String(root.current.y):'0';onEditingFinished:root.update('y',Number(text))}
                }
                IsleText{text:"Display enabled"}
                IsleButton{text:root.current && root.current.enabled?'Enabled':'Disabled';showText:true;selected:root.current?root.current.enabled:false;onClicked:root.update('enabled',!root.current.enabled)}
            }
            IsleText{Layout.fillWidth:true;text:"Aspect ratio selects a supported resolution. Scale changes interface size. Disabling every display or overlapping displays is prevented.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:12}
            IsleButton{text:"Preview changes";iconName:"monitor";showText:true;enabled:root.dirty;onClicked:Store.send({op:'displays-preview',displays:root.rows})}
            IsleText{Layout.fillWidth:true;text:"Changes revert after 20 seconds unless you choose Keep. Confirmed layouts are restored on login.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:12}
        }
    }
}
