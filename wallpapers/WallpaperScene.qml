import QtQuick
Item {
    id:root
    property int active:-1
    property int incoming:-1
    property var pending:null
    property var latest:null
    property bool busy:false
    property bool paused:false
    signal completed(int generation, string fallback)
    signal failed(int generation, string reason)
    function slot(i) { return i===0 ? first : second; }
    function submit(value) {
        paused=!!value.paused; first.paused=paused; second.paused=paused;
        if (latest && latest.generation===value.generation) return;
        latest=value;
        if (busy) { pending=value; return; }
        start(value);
    }
    function start(value) {
        busy=true; incoming=active===0?1:0;
        let next=slot(incoming); next.opacity=0; next.z=1;
        if(active>=0)slot(active).z=0;
        next.load(Object.assign({},value,{paused:paused}));
    }
    function prepared(index) {
        if(!busy || incoming!==index)return;
        let next=slot(index);
        if(active>=0 && next.request.preset==="efficient")slot(active).paused=true;
        fade.target=next; fade.duration=active<0?0:next.request.duration; fade.start();
    }
    function finish() {
        let next=slot(incoming);
        if(active>=0){slot(active).opacity=0;slot(active).clear();}
        active=incoming; incoming=-1;busy=false;
        completed(next.request.generation,next.failure);
        advance();
    }
    function reject(index,reason) {
        if(!busy || incoming!==index)return;
        let generation=slot(index).request.generation;
        slot(index).clear();incoming=-1;busy=false;failed(generation,reason);advance();
    }
    function advance(){if(pending){let value=pending;pending=null;Qt.callLater(function(){if(!busy)start(value);});}}
    WallpaperSlot {id:first;anchors.fill:parent;opacity:0;onReady:root.prepared(0);onFailed:reason=>root.reject(0,reason)}
    WallpaperSlot {id:second;anchors.fill:parent;opacity:0;onReady:root.prepared(1);onFailed:reason=>root.reject(1,reason)}
    NumberAnimation {id:fade;property:"opacity";from:0;to:1;easing.type:Easing.InOutCubic;onFinished:root.finish()}
}
