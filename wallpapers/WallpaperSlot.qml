import QtQuick
import QtMultimedia
Item {
    id: root
    property var request: null
    property bool prepared: false
    property bool hasFrame: false
    property bool paused: false
    property string failure: ""
    readonly property bool isVideo: !!request && !!request.video
    readonly property int fill: request && request.fit === "fit" ? VideoOutput.PreserveAspectFit : request && request.fit === "stretch" ? VideoOutput.Stretch : VideoOutput.PreserveAspectCrop
    signal ready()
    signal failed(string reason)
    function load(value) {
        clear(); request=value; paused=!!value.paused;
        if (isVideo && !paused) { deadline.restart(); player.play(); }
    }
    function clear() { deadline.stop(); player.stop(); request=null; prepared=false; hasFrame=false; failure=""; }
    function accept() { if (!prepared) { prepared=true; deadline.stop(); ready(); } }
    function fallback(reason) {
        if (!request) return;
        failure=reason; player.stop(); hasFrame=false;
        if (still.status===Image.Ready) accept();
        else if (still.status===Image.Error || !still.source.toString()) { deadline.stop(); failed(reason); }
    }
    onPausedChanged: {
        if (!isVideo || failure) return;
        if (paused) { player.pause(); if (!hasFrame && still.status===Image.Ready) accept(); }
        else { if (!hasFrame) deadline.restart(); player.play(); }
    }
    Rectangle { anchors.fill:parent; color:"#08090b" }
    Image {
        id:still; anchors.fill:parent; asynchronous:true; cache:false
        source:root.request ? (root.isVideo ? root.request.poster : root.request.url) : ""
        fillMode:root.fill; smooth:true
        onStatusChanged: {
            if (!root.request) return;
            if (status===Image.Ready && (!root.isVideo || root.paused || root.failure)) root.accept();
            if (status===Image.Error && (!root.isVideo || root.paused || root.failure)) root.failed("Could not load wallpaper image");
        }
    }
    VideoOutput {
        id:video; anchors.fill:parent; fillMode:root.fill
        opacity:root.hasFrame?1:0
        Behavior on opacity { enabled:root.prepared; NumberAnimation { duration:root.request ? root.request.duration : 0; easing.type:Easing.InOutCubic } }
    }
    MediaPlayer {
        id:player; source:root.isVideo && root.request ? root.request.url : ""
        videoOutput:video; loops:MediaPlayer.Infinite
        // Deliberately no AudioOutput: live wallpapers never join the audio graph.
        onErrorOccurred:(error,errorString)=>root.fallback(errorString)
    }
    Connections {
        target:video.videoSink
        function onVideoFrameChanged() {
            if (!root.hasFrame && !root.failure && root.request && video.videoSink.videoSize.width>0) { root.hasFrame=true; root.accept(); }
        }
    }
    Timer { id:deadline; interval:9000; onTriggered:root.fallback("Video did not produce a frame; using its preview") }
}
