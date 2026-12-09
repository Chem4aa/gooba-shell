import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtMultimedia
Rectangle {
 id:root;color:Store.colors.background;radius:16;border.width:1;border.color:Store.colors.border
 signal command(var message)
 signal toggleFullscreen()
 signal exitFullscreen()
 signal raiseRequested()
 signal quitRequested()
 property bool fullScreen:false
 property bool audioEnabled:true
 property var items:[]
 property int current:-1
 property var prefs:({volume:.7,muted:false,rate:1,repeat:"off",shuffle:false,slideshowSeconds:5,queueVisible:true})
 property string notice:""
 property bool slideshow:false
 property real zoom:1
 property int angle:0
 property bool initialized:false
 property alias player:decoder
 readonly property var entry:current>=0&&current<items.length?items[current]:null
 readonly property bool isPhoto:!!entry&&entry.kind==="photo"
 readonly property string title:entry?(isPhoto?entry.name:decoder.metaData.stringValue(MediaMetaData.Title)||entry.name):"Gooba Media"
 readonly property string artist:entry&&!isPhoto?decoder.metaData.stringValue(MediaMetaData.ContributingArtist):""
 function timeText(ms){let s=Math.max(0,Math.floor(ms/1000));let h=Math.floor(s/3600);return (h?h+":":"")+String(Math.floor(s/60)%60).padStart(2,"0")+":"+String(s%60).padStart(2,"0");}
 function preference(key,value){let p=Object.assign({},prefs);p[key]=value;prefs=p;if(initialized)persist.restart();}
 function receive(m){
  if(m.preferences){prefs=m.preferences;initialized=true;}
  if(m.error)notice=m.error;
  if(m.queue){
   if(m.queue.length){if(m.append){items=items.concat(m.queue).slice(0,1000);if(current<0)select(0);}else{decoder.stop();items=m.queue;select(0);}}
   notice=(m.errors||[]).join("\n");
  }
  if(m.decodedPhoto && m.decodedPhoto.uri){
   let next=items.slice();
   for(let i=0;i<next.length;i++){
    if((next[i].sourceUri||next[i].uri)===m.decodedPhoto.sourceUri || next[i].uri===m.decodedPhoto.sourceUri){
     next[i]=Object.assign({},next[i],{uri:m.decodedPhoto.uri,decoded:true});
    }
   }
   items=next;
   notice="";
  }
  if(m.control)control(m.control,m.value);
 }
 function select(index,play=true){
  if(index<0||index>=items.length)return;
  decoder.stop();decoder.source="";current=index;notice="";zoom=1;angle=0;
  if(!isPhoto){slideshow=false;decoder.source=entry.uri;if(play)decoder.play();}
  Qt.callLater(publish);
 }
 function advance(direction,ended=false){
  if(!items.length)return;
  if(ended&&prefs.repeat==="one"){select(current);return;}
  let next=current+direction;
  if(prefs.shuffle&&items.length>1)next=(current+1+Math.floor(Math.random()*(items.length-1)))%items.length;
  if(next<0||next>=items.length){if(prefs.repeat==="all")next=(next+items.length)%items.length;else{slideshow=false;return;}}
  select(next);
 }
 function togglePlay(){if(isPhoto)slideshow=!slideshow;else if(entry){if(decoder.playing)decoder.pause();else decoder.play();}}
 function seekTo(value){if(decoder.seekable){decoder.position=Math.max(0,Math.min(decoder.duration,value));command({op:"seeked",value:decoder.position});publish();}}
 function seek(delta){seekTo(decoder.position+delta);}
 function remove(index){let a=items.slice();a.splice(index,1);items=a;if(!items.length){decoder.stop();decoder.source="";current=-1;slideshow=false;}else if(index===current)select(Math.min(index,items.length-1));else if(index<current)current--;publish();}
 function move(index,step){let to=index+step;if(to<0||to>=items.length)return;let a=items.slice();let selected=entry;let item=a.splice(index,1)[0];a.splice(to,0,item);items=a;current=a.indexOf(selected);}
 function publish(){command({op:"state",value:{uri:entry&&!isPhoto?entry.uri:"",title:title,artist:artist,art:entry?entry.cover||"":"",status:decoder.playing?"Playing":decoder.playbackState===MediaPlayer.PausedState?"Paused":"Stopped",playing:decoder.playing,position:decoder.position,duration:decoder.duration,seekable:decoder.seekable&&!isPhoto,volume:prefs.volume,rate:prefs.rate,shuffle:prefs.shuffle,repeat:prefs.repeat,hasNext:current<items.length-1||prefs.repeat==="all",hasPrevious:current>0||prefs.repeat==="all"}});}
 function control(name,value){
  if(name==="PlayPause")togglePlay();
  else if(name==="Play"&&entry&&!isPhoto)decoder.play();
  else if(name==="Pause")decoder.pause();
  else if(name==="Stop"){decoder.stop();slideshow=false;}
  else if(name==="Next")advance(1);
  else if(name==="Previous")advance(-1);
  else if(name==="Seek")seek(value/1000);
  else if(name==="SetPosition"&&decoder.seekable)seekTo(value/1000);
  else if(name==="OpenUri")command({op:"open",files:[value]});
  else if(name==="Volume"){preference("muted",false);preference("volume",Math.max(0,Math.min(1,value)));}
  else if(name==="Rate")preference("rate",Math.max(.25,Math.min(3,value)));
  else if(name==="Shuffle")preference("shuffle",value);
  else if(name==="LoopStatus")preference("repeat",value==="Track"?"one":value==="Playlist"?"all":"off");
  else if(name==="Raise")raiseRequested();
  else if(name==="Quit")quitRequested();
 }
 Timer{id:persist;interval:250;onTriggered:{root.command({op:"preferences",value:root.prefs});root.publish();}}
 Timer{interval:1000;repeat:true;running:decoder.playing;onTriggered:root.publish()}
 Timer{interval:root.prefs.slideshowSeconds*1000;repeat:true;running:root.slideshow&&root.isPhoto;onTriggered:root.advance(1,true)}
 Loader{id:audioLoader;active:root.audioEnabled&&!!root.entry&&!root.isPhoto;sourceComponent:AudioOutput{volume:root.prefs.volume;muted:root.prefs.muted}}
 MediaPlayer {
  id:decoder;audioOutput:audioLoader.item
  videoOutput:video;playbackRate:root.prefs.rate
  onErrorOccurred:(error,errorString)=>{root.notice=errorString;root.slideshow=false;}
  onPlaybackStateChanged:Qt.callLater(root.publish)
  onMediaStatusChanged:if(mediaStatus===MediaPlayer.EndOfMedia)Qt.callLater(()=>root.advance(1,true))
 }
 FileDialog{id:openFiles;title:"Open media";fileMode:FileDialog.OpenFiles;nameFilters:[
  "All media (*.png *.jpg *.jpeg *.webp *.avif *.heic *.heif *.bmp *.gif *.apng *.tif *.tiff *.svg *.ico *.jxl *.tga *.qoi *.mp4 *.mkv *.webm *.mov *.avi *.m4v *.mpeg *.mpg *.ts *.m2ts *.ogv *.flv *.wmv *.3gp *.mp3 *.flac *.wav *.ogg *.oga *.opus *.m4a *.aac *.aiff *.wma *.alac *.ape *.wv *.mka)",
  "Images (*.png *.jpg *.jpeg *.jpe *.jfif *.webp *.avif *.heic *.heif *.bmp *.gif *.apng *.tif *.tiff *.svg *.ico *.jxl *.tga *.qoi *.ppm *.pgm *.pbm *.psd)",
  "Videos (*.mp4 *.mkv *.webm *.mov *.avi *.m4v *.mpeg *.mpg *.ts *.m2ts *.mts *.ogv *.flv *.wmv *.3gp *.vob)",
  "Audio (*.mp3 *.flac *.wav *.ogg *.oga *.opus *.m4a *.aac *.aiff *.aif *.wma *.alac *.ape *.wv *.mka *.mid *.midi)",
  "All files (*)"
 ];property bool appendQueue:false;onAccepted:root.command({op:"open",files:selectedFiles.map(v=>v.toString()),append:appendQueue})}
 FolderDialog{id:openFolder;title:"Open a media folder";onAccepted:root.command({op:"folder",path:selectedFolder.toString()})}
 DropArea{anchors.fill:parent;onDropped:drop=>{if(drop.hasUrls){root.command({op:"open",files:drop.urls.map(v=>v.toString()),append:false});drop.acceptProposedAction();}}}
 Shortcut{sequence:"Ctrl+O";onActivated:{openFiles.appendQueue=false;openFiles.open();}}
 Shortcut{sequence:"Space";onActivated:root.togglePlay()}
 Shortcut{sequence:"Left";onActivated:root.isPhoto?root.advance(-1):root.seek(-5000)}
 Shortcut{sequence:"Right";onActivated:root.isPhoto?root.advance(1):root.seek(5000)}
 Shortcut{sequence:"F";onActivated:root.toggleFullscreen()}
 Shortcut{sequence:"Escape";onActivated:root.exitFullscreen()}
 Shortcut{sequence:"M";onActivated:root.preference("muted",!root.prefs.muted)}
 ColumnLayout {
  anchors.fill:parent;anchors.margins:16;spacing:12
  RowLayout {
   BrandIcon{color:Store.accent;Layout.preferredWidth:32;Layout.preferredHeight:32}
   ColumnLayout{Layout.fillWidth:true;spacing:0
    IsleText{text:root.title;textFormat:Text.PlainText;Layout.fillWidth:true;elide:Text.ElideMiddle;font.pixelSize:18;font.bold:true}
    IsleText{text:root.artist||"GOOBA MEDIA · Videos / Music / Photos";textFormat:Text.PlainText;color:Store.muted;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
   }
   IsleButton{iconName:"folder";text:"Open";showText:true;onClicked:{openFiles.appendQueue=false;openFiles.open();}}
   IsleButton{text:"Folder";onClicked:openFolder.open()}
   IsleButton{iconName:"list";hint:"Show playlist";selected:root.prefs.queueVisible;onClicked:root.preference("queueVisible",!root.prefs.queueVisible)}
   IsleButton{iconName:"windows";hint:"Fullscreen · F / Escape";selected:root.fullScreen;onClicked:root.toggleFullscreen()}
  }
  RowLayout {
   Layout.fillWidth:true;Layout.fillHeight:true;spacing:12
   Rectangle {
    id:stage;Layout.fillWidth:true;Layout.fillHeight:true;radius:14;color:root.entry&&root.entry.kind==="video"?"#09090d":Store.colors.card;clip:true
    VideoOutput{id:video;anchors.fill:parent;visible:!!root.entry&&!root.isPhoto&&decoder.hasVideo;fillMode:VideoOutput.PreserveAspectFit}
    MouseArea{anchors.fill:parent;visible:video.visible;onClicked:root.togglePlay();onDoubleClicked:root.toggleFullscreen()}
    Flickable {
     id:photoView;anchors.fill:parent;visible:root.isPhoto;clip:true;boundsBehavior:Flickable.StopAtBounds
     contentWidth:Math.max(width,photoFrame.width);contentHeight:Math.max(height,photoFrame.height)
     Item {
      id:photoFrame;x:Math.max(0,(photoView.width-width)/2);y:Math.max(0,(photoView.height-height)/2)
      readonly property bool sideways:root.angle%180!==0
      readonly property real fit:Math.min(photoView.width/Math.max(1,sideways?photo.implicitHeight:photo.implicitWidth),photoView.height/Math.max(1,sideways?photo.implicitWidth:photo.implicitHeight))
      width:sideways?photo.height:photo.width;height:sideways?photo.width:photo.height
      Image{
       id:photo;anchors.centerIn:parent
       source:root.isPhoto?root.entry.uri:""
       asynchronous:true;cache:false;autoTransform:true
       sourceSize:(photoView.width>16&&photoView.height>16)
        ?Qt.size(Math.min(4096,Math.max(64,Math.ceil((photoFrame.sideways?photoView.height:photoView.width)*root.zoom*(Screen.devicePixelRatio||1)))),
                 Math.min(4096,Math.max(64,Math.ceil((photoFrame.sideways?photoView.width:photoView.height)*root.zoom*(Screen.devicePixelRatio||1)))))
        :Qt.size(2048,2048)
       retainWhileLoading:true;visible:!animated.visible
       width:implicitWidth*photoFrame.fit*root.zoom;height:implicitHeight*photoFrame.fit*root.zoom
       rotation:root.angle;fillMode:Image.PreserveAspectFit
       onStatusChanged:{
        if(status===Image.Error && root.entry){
         if(!root.entry.decoded){root.command({op:"decode-photo",uri:root.entry.sourceUri||root.entry.uri});}
         else root.notice="This image format could not be decoded.";
        }
       }
      }
      AnimatedImage{id:animated;anchors.centerIn:parent;visible:root.isPhoto&&!!root.entry&&/\.(gif|apng)$/i.test(root.entry.name||root.entry.uri||"");source:visible?root.entry.uri:"";playing:visible;cache:false;width:photo.width;height:photo.height;rotation:root.angle;fillMode:Image.PreserveAspectFit}
     }
     ScrollBar.horizontal:ScrollBar{}
     ScrollBar.vertical:ScrollBar{}
    }
    ColumnLayout {
     anchors.centerIn:parent;width:Math.max(100,parent.width-50);visible:!root.isPhoto&&!video.visible;spacing:16
     Image{visible:!!root.entry&&!!root.entry.cover;source:root.entry?root.entry.cover||"":"";asynchronous:true;sourceSize:Qt.size(512,512);fillMode:Image.PreserveAspectFit;Layout.preferredWidth:220;Layout.preferredHeight:220;Layout.alignment:Qt.AlignHCenter}
     BrandIcon{visible:!root.entry;color:Store.accent;Layout.alignment:Qt.AlignHCenter;Layout.preferredWidth:110;Layout.preferredHeight:110}
     IsleIcon{visible:!!root.entry&&!root.entry.cover;name:"media";color:Store.accent;Layout.alignment:Qt.AlignHCenter;Layout.preferredWidth:110;Layout.preferredHeight:110}
     IsleText{text:root.entry?root.title:"Your media, at home";textFormat:Text.PlainText;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap;font.pixelSize:24}
     IsleText{text:root.entry?(root.artist||"Audio playback"):"Open files or a folder, or drop videos, music and photos here.";textFormat:Text.PlainText;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.Wrap;color:Store.muted}
    }
   }
   Tile {
    visible:root.prefs.queueVisible;Layout.preferredWidth:250;Layout.fillHeight:true
    ColumnLayout{anchors.fill:parent;anchors.margins:12;spacing:8
     RowLayout{IsleText{text:"Playlist · "+root.items.length;Layout.fillWidth:true;font.bold:true}
      IsleButton{iconName:"plus";hint:"Add files";onClicked:{openFiles.appendQueue=true;openFiles.open();}}
      IsleButton{iconName:"trash";hint:"Clear playlist";enabled:root.items.length>0;onClicked:{decoder.stop();decoder.source="";root.items=[];root.current=-1;root.slideshow=false;root.publish();}}
     }
     ListView{id:queueView;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;model:root.items;spacing:4;currentIndex:root.current;onCurrentIndexChanged:positionViewAtIndex(currentIndex,ListView.Contain);ScrollBar.vertical:ScrollBar{}
      delegate:Rectangle{
       required property var modelData;required property int index;width:queueView.width;height:66;radius:9;color:index===root.current?Qt.alpha(Store.accent,.18):"transparent"
       MouseArea{anchors.fill:parent;onClicked:root.select(index)}
       ColumnLayout{anchors.fill:parent;anchors.margins:7;spacing:2
        IsleText{Layout.fillWidth:true;text:modelData.name;textFormat:Text.PlainText;elide:Text.ElideMiddle;color:index===root.current?Store.accent:Store.ink}
        RowLayout{IsleText{text:modelData.kind;Layout.fillWidth:true;font.pixelSize:10;color:Store.muted}
         IsleButton{implicitHeight:24;implicitWidth:24;iconSize:14;iconName:"up";hint:"Move earlier";onClicked:root.move(index,-1)}
         IsleButton{implicitHeight:24;implicitWidth:24;iconSize:14;iconName:"close";hint:"Remove from playlist";onClicked:root.remove(index)}
        }
       }
      }
     }
    }
   }
  }
  IsleText{visible:root.notice!=="";text:root.notice;textFormat:Text.PlainText;Layout.fillWidth:true;wrapMode:Text.Wrap;maximumLineCount:3;color:Store.accent;font.pixelSize:12}
  ColumnLayout {
   visible:!!root.entry&&!root.isPhoto;Layout.fillWidth:true;spacing:4
   RowLayout{IsleText{text:root.timeText(timeline.pressed?timeline.value:decoder.position);font.pixelSize:11}
    MediaSeek{id:timeline;Layout.fillWidth:true;from:0;to:Math.max(1,decoder.duration);value:decoder.position;enabled:decoder.seekable;onPressedChanged:if(!pressed&&decoder.seekable)root.seekTo(value);onMoved:if(!pressed)root.seekTo(value)}
    IsleText{text:root.timeText(decoder.duration);font.pixelSize:11}
   }
   RowLayout{
    IsleText{text:"Speed";font.pixelSize:11;color:Store.muted}
    IsleCombo{Layout.preferredWidth:100;displayText:root.prefs.rate+"×";model:["0.25×","0.5×","0.75×","1×","1.25×","1.5×","2×","3×"];currentIndex:[.25,.5,.75,1,1.25,1.5,2,3].indexOf(root.prefs.rate);onActivated:root.preference("rate",[.25,.5,.75,1,1.25,1.5,2,3][currentIndex])}
    IsleCombo{Layout.preferredWidth:160;visible:decoder.audioTracks.length>1;model:Array.from(decoder.audioTracks,(t,i)=>"Audio "+(i+1)+(t.stringValue(MediaMetaData.Language)?" · "+t.stringValue(MediaMetaData.Language):""));currentIndex:decoder.activeAudioTrack;onActivated:decoder.activeAudioTrack=currentIndex}
    IsleCombo{Layout.preferredWidth:160;visible:decoder.subtitleTracks.length>0;model:["Subtitles off"].concat(Array.from(decoder.subtitleTracks,(t,i)=>"Subtitle "+(i+1)+(t.stringValue(MediaMetaData.Language)?" · "+t.stringValue(MediaMetaData.Language):"")));currentIndex:decoder.activeSubtitleTrack+1;onActivated:decoder.activeSubtitleTrack=currentIndex-1}
    Item{Layout.fillWidth:true}
    IsleButton{iconName:"volume";hint:"Mute · M";selected:root.prefs.muted;onClicked:root.preference("muted",!root.prefs.muted)}
    MediaSeek{Layout.preferredWidth:130;from:0;to:1;value:root.prefs.volume;onMoved:root.preference("volume",value)}
    IsleText{text:Math.round(root.prefs.volume*100)+"%";font.pixelSize:11;Layout.preferredWidth:36}
   }
  }
  RowLayout{
   visible:root.isPhoto;Layout.fillWidth:true
   IsleButton{text:"−";hint:"Zoom out";onClicked:root.zoom=Math.max(.25,root.zoom/1.25)}
   IsleButton{text:Math.round(root.zoom*100)+"% fit";hint:"Reset fit";onClicked:root.zoom=1}
   IsleButton{text:"+";hint:"Zoom in";onClicked:root.zoom=Math.min(16,root.zoom*1.25)}
   IsleButton{text:"Rotate left";onClicked:root.angle=(root.angle+270)%360}
   IsleButton{text:"Rotate right";onClicked:root.angle=(root.angle+90)%360}
   Item{Layout.fillWidth:true}
   IsleText{text:"Slideshow";font.pixelSize:11;color:Store.muted}
   IsleCombo{model:["2 s","5 s","10 s","20 s"];currentIndex:[2,5,10,20].indexOf(root.prefs.slideshowSeconds);onActivated:root.preference("slideshowSeconds",[2,5,10,20][currentIndex])}
  }
  RowLayout{
   Layout.fillWidth:true
   IsleButton{text:"Shuffle";selected:root.prefs.shuffle;onClicked:root.preference("shuffle",!root.prefs.shuffle)}
   IsleButton{text:"Repeat: "+root.prefs.repeat;selected:root.prefs.repeat!=="off";onClicked:root.preference("repeat",root.prefs.repeat==="off"?"all":root.prefs.repeat==="all"?"one":"off")}
   Item{Layout.fillWidth:true}
   IsleButton{iconName:"back";hint:"Previous file";enabled:!!root.entry;onClicked:root.advance(-1)}
   IsleButton{iconName:(root.isPhoto?root.slideshow:decoder.playing)?"pause":"play";text:root.isPhoto?(root.slideshow?"Pause slides":"Slideshow"):(decoder.playing?"Pause":"Play");showText:true;selected:true;enabled:!!root.entry;onClicked:root.togglePlay()}
   IsleButton{iconName:"forward";hint:"Next file";enabled:!!root.entry;onClicked:root.advance(1)}
   Item{Layout.fillWidth:true}
   IsleText{text:root.items.length?(root.current+1)+" / "+root.items.length:"Space · play/pause";color:Store.muted;font.pixelSize:11}
  }
 }
 Component.onDestruction:if(initialized)command({op:"preferences",value:prefs})
}
