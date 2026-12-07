//@ pragma UseQApplication
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "ui"
ShellRoot {
 id:root
 property bool closing:false
 Timer{id:closeDeadline;interval:2000;onTriggered:Qt.quit()}
 Process {
  id:bridge;command:['python3',decodeURIComponent(Qt.resolvedUrl('backend/media_library.py').toString().replace('file://',''))];running:true;stdinEnabled:true
  onStarted:write(JSON.stringify({op:'init'})+'\n')
  stdout:SplitParser{onRead:line=>{try{let message=JSON.parse(line);if(message.closed)Qt.quit();else view.receive(message);}catch(e){view.notice='Media service: '+e;}}}
  stderr:SplitParser{onRead:line=>console.warn(line)}
  onExited:{if(root.closing)Qt.quit();else view.notice='Media service stopped. Reopen Gooba Media to restore file opening and saved preferences.';}
 }
 Window {
  id:window;visible:true;title:view.title+' — Gooba Media';width:1100;height:760;minimumWidth:820;minimumHeight:560;color:'transparent'
  onClosing:close=>{close.accepted=false;if(!root.closing){root.closing=true;view.player.stop();if(bridge.running){bridge.write(JSON.stringify({op:'close',value:view.prefs})+'\n');closeDeadline.start();}else Qt.quit();}}
  GoobaPlayer{id:view;anchors.fill:parent;fullScreen:window.visibility===Window.FullScreen
   onCommand:message=>bridge.write(JSON.stringify(message)+'\n')
   onToggleFullscreen:window.visibility=fullScreen?Window.Windowed:Window.FullScreen
   onExitFullscreen:window.visibility=Window.Windowed
   onRaiseRequested:{window.show();window.raise();window.requestActivate();}
   onQuitRequested:window.close()
  }
 }
 property string configDir:(Quickshell.env('XDG_CONFIG_HOME')||(Quickshell.env('HOME')+'/.config'))+'/gooba-shell'
 FileView{path:root.configDir+'/cache/palette.json';watchChanges:true;onFileChanged:reload();onLoaded:{try{let p=JSON.parse(text());if(p.accent)Store.colors=p;}catch(e){}}}
 FileView{path:root.configDir+'/settings.json';watchChanges:true;onFileChanged:reload();onLoaded:{try{let p=JSON.parse(text());if(p.appearance)Store.config=p;}catch(e){}}}
}
