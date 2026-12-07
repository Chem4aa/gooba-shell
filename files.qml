//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"
import "files"
ShellRoot {
 id:root
 property string configDir:(Quickshell.env('XDG_CONFIG_HOME')||(Quickshell.env('HOME')+'/.config'))+'/gooba-shell'
 property var pickerConfig:{let raw=Quickshell.env('GOOBA_FILES_PICKER')||'';if(!raw)return null;try{return JSON.parse(raw);}catch(e){return null;}}
 property bool pickerDone:false
 Timer{id:quitFallback;interval:1500;onTriggered:Qt.quit()}
 FileView{path:root.configDir+'/cache/theme/icons.json';watchChanges:true;onFileChanged:reload();onLoaded:{try{Store.themeIcons=JSON.parse(text());}catch(e){}}}
 Process {
  id:bridge;command:['python3',decodeURIComponent(Qt.resolvedUrl('backend/file_manager.py').toString().replace('file://',''))];running:true;stdinEnabled:true
  stdout:SplitParser{onRead:line=>{try{let msg=JSON.parse(line);if(msg.pickerClosed){root.pickerDone=true;Qt.quit();}else manager.receive(msg);}catch(e){manager.notice='File service response: '+e;}}}
  stderr:SplitParser{onRead:line=>console.warn(line)}
  onStarted:write(JSON.stringify({op:'init'})+'\n')
  onExited:{if(root.pickerConfig)Qt.quit();else manager.notice='The file service stopped. Close and reopen Gooba Files.';}
 }
 FloatingWindow {
  visible:true
  title:root.pickerConfig?(root.pickerConfig.title+' — Gooba Files'):'Gooba Files'
  implicitWidth:root.pickerConfig?1080:1200;implicitHeight:root.pickerConfig?720:800
  minimumSize:Qt.size(860,520);color:"transparent"
  onVisibleChanged:if(!visible){
   if(root.pickerConfig&&!root.pickerDone){root.pickerDone=true;manager.cancelPicker();quitFallback.start();}
   else Qt.quit();
  }
  FileManager{
   id:manager;anchors.fill:parent
   initialLocation:root.pickerConfig?root.pickerConfig.currentFolder:(Quickshell.env('GOOBA_FILES_LOCATION')||'')
   pickerConfig:root.pickerConfig
   selectUri:Quickshell.env('GOOBA_FILES_SELECT')||''
   propertiesUri:Quickshell.env('GOOBA_FILES_PROPERTIES')||''
   onCommand:message=>bridge.write(JSON.stringify(message)+'\n')
   onPickerSubmitted:{root.pickerDone=true;quitFallback.start();}
  }
 }
 FileView{id:palette;path:root.configDir+'/cache/palette.json';watchChanges:true;onFileChanged:reload();onLoaded:{try{let p=JSON.parse(text());if(p.accent)Store.colors=p;}catch(e){}}}
 FileView{path:root.configDir+'/settings.json';watchChanges:true;onFileChanged:reload();onLoaded:{try{let config=JSON.parse(text());if(config.appearance)Store.config=config;}catch(e){}}}
}
