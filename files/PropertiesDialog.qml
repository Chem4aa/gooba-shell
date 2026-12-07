import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../ui"
Popup {
 id:dialog
 required property var manager
 property var info:({})
 property var diskInfo:null
 property var usage:null
 property bool canGoBack:false
 signal goBack()
 signal openFolder(string uri)
 signal drillDown(var row)
 signal stopScan()
 signal rescan(string uri)
 signal cancelled()
 anchors.centerIn:parent
 width:Math.min(560,parent?parent.width-40:560)
 height:Math.min(640,parent?parent.height-40:640)
 padding:20;modal:true;focus:true
 onClosed:dialog.cancelled()
 background:Rectangle{
  radius:Math.min(20,Store.config.appearance.cardRadius||18)
  color:Store.colors.background
  border.width:1;border.color:Store.accent
 }
 readonly property bool isDir:!!diskInfo || !!info.directory
 readonly property var volume:diskInfo || info.volume || null
 function formatTime(epoch){return epoch?new Date(epoch*1000).toLocaleString():'—';}
 contentItem:ColumnLayout {
  spacing:14
  RowLayout {
   Layout.fillWidth:true;spacing:12
   IsleButton{visible:dialog.canGoBack;subtle:true;iconName:'back';hint:'Back to parent';onClicked:dialog.goBack()}
   Item {
    Layout.preferredWidth:44;Layout.preferredHeight:44
    IsleIcon{anchors.centerIn:parent;width:34;height:34;visible:!!dialog.diskInfo;name:'disk';color:Store.accent}
    FileGlyph{anchors.fill:parent;visible:!dialog.diskInfo;entry:dialog.info}
   }
   ColumnLayout {
    Layout.fillWidth:true;spacing:2
    IsleText{Layout.fillWidth:true;text:dialog.diskInfo?dialog.diskInfo.name:(dialog.info.name||'Properties');font.pixelSize:19;font.bold:true;elide:Text.ElideRight}
    IsleText{Layout.fillWidth:true;color:Store.muted;font.pixelSize:11;elide:Text.ElideRight;text:dialog.diskInfo?(dialog.diskInfo.device?dialog.diskInfo.device+' · '+dialog.diskInfo.fstype:dialog.diskInfo.fstype):(dialog.info.mimeDescription||dialog.info.mime||'')+(dialog.info.symlink?' · Symbolic link':'')}
   }
   IsleButton{subtle:true;iconName:'close';hint:'Close';onClicked:dialog.close()}
  }
  ScrollView {
   id:bodyScroll;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
   ColumnLayout {
    width:bodyScroll.availableWidth;spacing:12
    Rectangle {
     visible:!!dialog.volume
     Layout.fillWidth:true;implicitHeight:volCol.implicitHeight+24;radius:14
     color:Qt.alpha(Store.colors.card,.55);border.width:1;border.color:Qt.alpha(Store.colors.border,.55)
     ColumnLayout {
      id:volCol;spacing:8
      anchors{left:parent.left;right:parent.right;top:parent.top;margins:12}
      RowLayout {
       Layout.fillWidth:true
       IsleText{text:dialog.diskInfo?'DISK SPACE':'VOLUME SPACE';color:Store.muted;font.pixelSize:10;font.bold:true}
       Item{Layout.fillWidth:true}
       IsleText{text:dialog.volume?dialog.manager.bytes(dialog.volume.free)+' free':'';color:Store.accent;font.pixelSize:12;font.bold:true}
      }
      Rectangle {
       Layout.fillWidth:true;height:7;radius:3.5;color:Qt.alpha(Store.colors.border,.45);clip:true
       Rectangle{height:parent.height;radius:3.5;width:dialog.volume?Math.max(4,parent.width*Math.min(1,(dialog.volume.percent||0)/100)):0;color:Store.accent}
      }
      RowLayout {
       Layout.fillWidth:true
       IsleText{text:dialog.volume?dialog.manager.bytes(dialog.volume.used)+' used of '+dialog.manager.bytes(dialog.volume.total):'';color:Store.muted;font.pixelSize:11}
       Item{Layout.fillWidth:true}
       IsleText{text:dialog.volume?(dialog.volume.percent||0).toFixed(1)+'% used':'';color:Store.muted;font.pixelSize:11}
      }
     }
    }
    Rectangle {
     Layout.fillWidth:true;implicitHeight:detailsGrid.implicitHeight+24;radius:14
     color:Qt.alpha(Store.colors.card,.55);border.width:1;border.color:Qt.alpha(Store.colors.border,.55)
     GridLayout {
      id:detailsGrid;anchors{left:parent.left;right:parent.right;top:parent.top;margins:12}
      columns:2;columnSpacing:14;rowSpacing:7
      IsleText{text:'Location';color:Store.muted;font.pixelSize:11;Layout.alignment:Qt.AlignTop}
      IsleText{Layout.fillWidth:true;text:dialog.info.path||dialog.info.uri||(dialog.diskInfo?dialog.diskInfo.mountpoint:'—');font.pixelSize:11;wrapMode:Text.WrapAnywhere}
      IsleText{text:'Type';color:Store.muted;font.pixelSize:11;Layout.alignment:Qt.AlignTop}
      IsleText{Layout.fillWidth:true;text:(dialog.info.mimeDescription||dialog.info.mime||'—')+(dialog.info.mime&&dialog.info.mimeDescription&&dialog.info.mimeDescription!==dialog.info.mime?' ('+dialog.info.mime+')':'');font.pixelSize:11;wrapMode:Text.WrapAnywhere}
      IsleText{text:dialog.isDir?'Contents':'Size';color:Store.muted;font.pixelSize:11;Layout.alignment:Qt.AlignTop}
      IsleText{Layout.fillWidth:true;font.pixelSize:11;wrapMode:Text.WordWrap;text:{
       if(dialog.isDir){
        if(!dialog.usage)return '—';
        let summary=dialog.manager.bytes(dialog.usage.size||0)+' · '+(dialog.usage.files||0)+' files, '+(dialog.usage.folders||0)+' folders';
        if(dialog.usage.scanning)return 'Calculating… '+summary;
        if(dialog.usage.cancelled)return summary+' (stopped)';
        return summary+(dialog.usage.skipped?' · '+dialog.usage.skipped+' skipped':'');
       }
       let s=dialog.info.size||0;return dialog.manager.bytes(s)+' ('+s.toLocaleString()+' B)';
      }}
      IsleText{visible:!!dialog.info.symlinkTarget;text:'Target';color:Store.muted;font.pixelSize:11;Layout.alignment:Qt.AlignTop}
      IsleText{visible:!!dialog.info.symlinkTarget;Layout.fillWidth:true;text:dialog.info.symlinkTarget||'';font.pixelSize:11;wrapMode:Text.WrapAnywhere}
      IsleText{text:'Modified';color:Store.muted;font.pixelSize:11}
      IsleText{Layout.fillWidth:true;text:dialog.formatTime(dialog.info.modified);font.pixelSize:11}
      IsleText{visible:!!dialog.info.created;text:'Created';color:Store.muted;font.pixelSize:11}
      IsleText{visible:!!dialog.info.created;Layout.fillWidth:true;text:dialog.formatTime(dialog.info.created);font.pixelSize:11}
      IsleText{visible:!!dialog.info.owner;text:'Owner';color:Store.muted;font.pixelSize:11}
      IsleText{visible:!!dialog.info.owner;Layout.fillWidth:true;text:(dialog.info.owner||'')+(dialog.info.group?' : '+dialog.info.group:'');font.pixelSize:11}
      IsleText{visible:!!dialog.info.modeText;text:'Permissions';color:Store.muted;font.pixelSize:11}
      IsleText{visible:!!dialog.info.modeText;Layout.fillWidth:true;text:(dialog.info.modeText||'')+(dialog.info.modeOctal?' ('+dialog.info.modeOctal+')':'');font.pixelSize:11;font.family:'monospace'}
     }
    }
    Rectangle {
     visible:dialog.isDir
     Layout.fillWidth:true;implicitHeight:usageCol.implicitHeight+24;radius:14
     color:Qt.alpha(Store.colors.card,.55);border.width:1;border.color:Qt.alpha(Store.colors.border,.55)
     ColumnLayout {
      id:usageCol;spacing:8
      anchors{left:parent.left;right:parent.right;top:parent.top;margins:12}
      RowLayout {
       Layout.fillWidth:true;spacing:8
       IsleText{text:'LARGEST FOLDERS & ITEMS';color:Store.muted;font.pixelSize:10;font.bold:true}
       Item{Layout.fillWidth:true}
       IsleButton{visible:!!dialog.usage && dialog.usage.scanning;subtle:true;text:'Stop';showText:true;implicitHeight:26;onClicked:dialog.stopScan()}
       IsleButton{visible:!!dialog.usage && !dialog.usage.scanning;subtle:true;iconName:'reboot';hint:'Rescan folder sizes';implicitHeight:26;implicitWidth:26;onClicked:dialog.rescan(dialog.info.uri||(dialog.diskInfo?dialog.diskInfo.uri:''))}
      }
      IsleText{visible:!dialog.usage || !(dialog.usage.top&&dialog.usage.top.length);Layout.fillWidth:true;color:Store.muted;font.pixelSize:11;text:dialog.usage&&dialog.usage.scanning?'Scanning folders…':'No items inside this folder.'}
      Repeater {
       model:dialog.usage && dialog.usage.top ? dialog.usage.top : []
       delegate:Rectangle {
        required property var modelData
        Layout.fillWidth:true;implicitHeight:itemCol.implicitHeight+12;radius:10
        color:rowMouse.containsMouse?Qt.alpha(Store.accent,.12):Qt.alpha(Store.colors.background,.35)
        border.width:1;border.color:rowMouse.containsMouse?Qt.alpha(Store.accent,.45):'transparent'
        MouseArea {
         id:rowMouse;anchors.fill:parent;hoverEnabled:true;cursorShape:modelData.directory?Qt.PointingHandCursor:Qt.ArrowCursor
         onClicked:if(modelData.directory){dialog.openFolder(modelData.uri);dialog.close();}
        }
        ColumnLayout {
         id:itemCol;spacing:4
         anchors{left:parent.left;right:parent.right;top:parent.top;margins:6}
         RowLayout {
          Layout.fillWidth:true;spacing:6
          IsleIcon{Layout.preferredWidth:15;Layout.preferredHeight:15;name:modelData.directory?'folder':'file';color:modelData.directory?Store.accent:Store.muted}
          IsleText{Layout.fillWidth:true;text:modelData.name;font.pixelSize:11;elide:Text.ElideRight}
          IsleText{text:dialog.manager.bytes(modelData.size||0);font.pixelSize:11;font.bold:true}
          IsleText{text:(modelData.share||0).toFixed(1)+'%';color:Store.muted;font.pixelSize:10;Layout.preferredWidth:38;horizontalAlignment:Text.AlignRight}
          IsleButton{visible:modelData.directory;subtle:true;iconName:'forward';iconSize:12;implicitWidth:22;implicitHeight:22;hint:'Inspect this folder';onClicked:dialog.drillDown(modelData)}
         }
         Rectangle {
          Layout.fillWidth:true;height:4;radius:2;color:Qt.alpha(Store.colors.border,.35);clip:true
          Rectangle{height:parent.height;radius:2;width:Math.max(3,parent.width*Math.min(1,(modelData.share||0)/100));color:modelData.directory?Store.accent:Store.muted}
         }
        }
       }
      }
     }
    }
   }
  }
  RowLayout {
   Layout.fillWidth:true;spacing:8
   IsleButton{visible:dialog.isDir;subtle:true;iconName:'folder';text:'Open folder';showText:true;onClicked:{dialog.openFolder(dialog.info.uri||(dialog.diskInfo?dialog.diskInfo.uri:''));dialog.close();}}
   Item{Layout.fillWidth:true}
   IsleButton{text:'Close';showText:true;selected:true;onClicked:dialog.close()}
  }
 }
}
