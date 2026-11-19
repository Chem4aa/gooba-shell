//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"
import "files"
ShellRoot {
 id:root
 FileView{path:decodeURIComponent(Qt.resolvedUrl('../cache/theme/icons.json').toString().replace('file://',''));watchChanges:true;onFileChanged:reload();onLoaded:{try{Store.themeIcons=JSON.parse(text());}catch(e){}}}
 Process {
  id:bridge;command:['python3',decodeURIComponent(Qt.resolvedUrl('backend/file_manager.py').toString().replace('file://',''))];running:true;stdinEnabled:true
  stdout:SplitParser{onRead:line=>{try{manager.receive(JSON.parse(line));}catch(e){manager.notice='File service response: '+e;}}}
  stderr:SplitParser{onRead:line=>console.warn(line)}
  onStarted:write(JSON.stringify({op:'init'})+'\n')
  onExited:manager.notice='The file service stopped. Close and reopen Gooba Files.'
 }
 FloatingWindow {
  visible:true;title:'Gooba Files';implicitWidth:1200;implicitHeight:800;minimumSize:Qt.size(960,560);color:"transparent"
  onVisibleChanged:if(!visible)Qt.quit()
  FileManager{id:manager;anchors.fill:parent;initialLocation:Quickshell.env('GOOBA_FILES_LOCATION')||'';onCommand:message=>bridge.write(JSON.stringify(message)+'\n')}
 }
 FileView{id:palette;path:decodeURIComponent(Qt.resolvedUrl('../cache/palette.json').toString().replace('file://',''));watchChanges:true;onFileChanged:reload();onLoaded:{try{let p=JSON.parse(text());if(p.accent)Store.colors=p;}catch(e){}}}
 FileView{path:decodeURIComponent(Qt.resolvedUrl('../settings.json').toString().replace('file://',''));watchChanges:true;onFileChanged:reload();onLoaded:{try{let config=JSON.parse(text());if(config.appearance)Store.config=config;}catch(e){}}}
}
