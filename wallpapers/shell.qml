import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
ShellRoot {
    id:root
    property string monitor:Quickshell.env("GOOBA_WALLPAPER_MONITOR")
    readonly property var targetScreen:Quickshell.screens.find(s=>s.name===root.monitor) || null
    function report(generation,error,fallback) { console.log("GOOBA_WALLPAPER "+JSON.stringify({generation:generation,error:error,fallback:fallback})); }
    PanelWindow {
        screen:root.targetScreen
        visible:root.targetScreen!==null
        anchors{left:true;right:true;top:true;bottom:true}
        exclusionMode:ExclusionMode.Ignore; color:"#08090b"
        WlrLayershell.layer:WlrLayer.Background
        WlrLayershell.namespace:"gooba-wallpapers"
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        mask:Region{}
        WallpaperScene {
            id:scene;anchors.fill:parent
            onCompleted:(generation,fallback)=>root.report(generation,"",fallback)
            onFailed:(generation,reason)=>root.report(generation,reason,"")
        }
    }
    FileView {
        path:Quickshell.env("GOOBA_WALLPAPER_CONTROL");watchChanges:true
        onFileChanged:reload()
        onLoaded:{try{scene.submit(JSON.parse(text()));}catch(error){console.warn("Invalid wallpaper control:",error);}}
    }
}
