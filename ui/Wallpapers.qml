import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    property string monitor:"*"
    property string selectedPath:""
    readonly property var selection:Store.wallpaperLibrary.find(row=>row.path===selectedPath) || null
    spacing:14
    RowLayout {
        IsleIcon{name:"wallpaper";color:Store.accent;Layout.preferredWidth:28;Layout.preferredHeight:28}
        IsleText{text:"Wallpapers";font.pixelSize:25;Layout.fillWidth:true}
        IsleButton{iconName:"close";hint:"Close";onClicked:Store.wallpaperOpen=false}
    }
    RowLayout {
        Field{id:folder;Layout.fillWidth:true;text:Store.config.wallpaper.folder;placeholderText:"Wallpaper folder";onAccepted:refresh.clicked()}
        IsleButton{id:refresh;text:"Open folder";onClicked:{Store.set("wallpaper.folder",folder.text);Store.send({op:"wallpaper-library"})}}
    }
    RowLayout {
        Layout.fillWidth:true;Layout.fillHeight:true;spacing:16
        GridView {
            id:grid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
            cellWidth:width/Math.max(1,Math.floor(width/190));cellHeight:154
            model:Store.wallpaperLibrary
            delegate:Tile {
                required property var modelData
                width:grid.cellWidth-10;height:grid.cellHeight-10
                border.color:root.selectedPath===modelData.path?Store.accent:Store.colors.border
                border.width:root.selectedPath===modelData.path?2:1
                ColumnLayout {
                    anchors.fill:parent;anchors.margins:8;spacing:6
                    Image{Layout.fillWidth:true;Layout.fillHeight:true;source:modelData.preview;fillMode:Image.PreserveAspectFit;asynchronous:true}
                    IsleText{text:(modelData.video?"▶  ":"")+modelData.name;Layout.fillWidth:true;font.pixelSize:11}
                }
                MouseArea{anchors.fill:parent;onClicked:root.selectedPath=modelData.path;onDoubleClicked:if(!modelData.error)apply.clicked()}
            }
            IsleText{anchors.centerIn:parent;visible:grid.count===0;text:Store.wallpaperLoading?"Loading previews…":"No wallpapers in this folder";color:Store.muted}
        }
        ColumnLayout {
            Layout.preferredWidth:300;Layout.maximumWidth:340;Layout.fillHeight:true;spacing:12
            Tile {
                Layout.fillWidth:true;Layout.fillHeight:true;clip:true
                Image{anchors.fill:parent;anchors.margins:8;source:root.selection?root.selection.preview:"";fillMode:Image.PreserveAspectFit;asynchronous:true}
                IsleText{anchors.centerIn:parent;visible:!root.selection;text:"Select a wallpaper";color:Store.muted}
            }
            IsleText{text:root.selection?root.selection.name:"";wrapMode:Text.WordWrap;Layout.fillWidth:true}
            IsleText{text:root.selection && root.selection.video?"Video · cached frame preview":"Image wallpaper";visible:!!root.selection;color:Store.muted}
            IsleCombo {
                Layout.fillWidth:true;model:["All monitors"].concat(Store.state.monitors.map(m=>m.name))
                onActivated:root.monitor=currentIndex===0?"*":model[currentIndex]
                palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card
            }
            IsleButton{id:apply;Layout.fillWidth:true;selected:true;text:root.monitor==="*"?"Apply to all monitors":"Apply wallpaper";enabled:!!root.selection && !root.selection.error && Store.state.monitors.length>0;onClicked:Store.changeWallpaper({op:"wallpaper",monitor:root.monitor,value:root.selectedPath})}
            IsleButton{Layout.fillWidth:true;text:"Remove current wallpaper";onClicked:Store.changeWallpaper({op:"wallpaper-remove",value:root.monitor})}
        }
    }
    IsleText{text:Store.wallpaperLibraryError || (root.selection?root.selection.error:"") || (Store.wallpaperApplied===root.selectedPath && root.selectedPath?"Wallpaper applied":Store.wallpaperLoading?"Generating cached previews…":"Select an image or video. Previews are cached between visits.");Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.accent}
    IsleText{visible:Store.message!=="";text:Store.message;Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
}
