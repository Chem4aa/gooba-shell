import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
Scope {
    id:root
    property var capture:null
    property int loaded:0
    signal expired()
    onCaptureChanged:{loaded=0;settle.stop();if(capture)watchdog.restart();else watchdog.stop()}
    FileView{id:ready;path:root.capture?root.capture.ready:"";blockWrites:true}
    // Allow two display frames after decoding, without a fixed 200 ms pause.
    Timer{id:settle;interval:34;onTriggered:if(root.capture)ready.setText("ready")}
    Timer{id:watchdog;interval:150000;onTriggered:root.expired()}
    Variants {
        model:Quickshell.screens
        PanelWindow {
            id:frozenWindow
            required property var modelData
            screen:modelData
            visible:root.capture!==null
            readonly property var geometry:root.capture?(root.capture.monitors.find(m=>m.name===modelData.name) || modelData):modelData
            anchors{top:true;bottom:true;left:true;right:true}
            color:"black";exclusionMode:ExclusionMode.Ignore
            WlrLayershell.layer:WlrLayer.Overlay
            WlrLayershell.namespace:"obsidian-capture"
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
            mask:Region{}
            Item {
                anchors.fill:parent;clip:true
                Image {
                    x:root.capture?root.capture.x-frozenWindow.geometry.x:0
                    y:root.capture?root.capture.y-frozenWindow.geometry.y:0
                    width:sourceSize.width;height:sourceSize.height
                    source:root.capture?root.capture.image:""
                    cache:false
                    onStatusChanged:if(status===Image.Ready && ++root.loaded===Quickshell.screens.length)settle.start()
                }
            }
        }
    }
}
