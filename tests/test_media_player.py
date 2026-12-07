import json,os,shutil,subprocess,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from media_library import queue,folder,preferences,DEFAULTS,local_path,desktop_entry
class LibraryTests(unittest.TestCase):
 def test_local_uri_spaces_dedup_and_unsupported(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'music #1 %.mp3';p.touch()
   rows,errors=queue([str(p),p.as_uri(),'https://example.org/test.mp4',str(Path(d)/'missing.mp4')])
   self.assertEqual(len(rows),1);self.assertEqual(rows[0]['kind'],'music');self.assertEqual(len(errors),2);self.assertEqual(local_path(p.as_uri()),p)
 def test_folder_sort_and_types(self):
  with tempfile.TemporaryDirectory() as d:
   for name in ('clip10.mp4','clip2.mp4','picture.png','song.FLAC','secret.txt'):(Path(d)/name).touch()
   rows,errors=folder(d);self.assertFalse(errors);self.assertEqual([r['name'] for r in rows],['clip2.mp4','clip10.mp4','picture.png','song.FLAC'])
 def test_preferences_reject_bad_values(self):
  self.assertEqual(preferences({}),DEFAULTS)
  for data in ({'volume':2},{'volume':float('nan')},{'rate':0},{'repeat':'bad'},{'shuffle':1}):
   with self.assertRaises(ValueError):preferences(data)
 def test_open_with_remembers_gooba_media(self):
  from file_manager import Files
  with tempfile.TemporaryDirectory() as d:
   f=Path(d)/'clip.mp4';f.write_bytes(b'fake fixture')
   files=Files(Path(d)/'settings')
   with patch('file_manager.subprocess.Popen') as spawn:
    files.open_file(f.as_uri(),'gooba-media.desktop');files.open_file(f.as_uri())
    self.assertEqual(spawn.call_count,2);self.assertEqual(spawn.call_args.args[0][-1],f.as_uri())
   self.assertIn('gooba-media.desktop',files.preferences()['fileApps'].values())
 def test_mpris_metadata_and_units(self):
  from media_mpris import properties
  props=properties({'uri':'file:///tmp/a.mp4','title':'Sample','position':1234,'duration':6000,'playing':True})
  self.assertEqual(props['PlaybackStatus'].unpack(),'Playing');self.assertEqual(props['Position'].unpack(),1234000)
  self.assertEqual(props['Metadata'].unpack()['mpris:length'],6000000)
  self.assertEqual(properties({})['Metadata'].unpack(),{})
 def test_desktop_entry_is_multi_file(self):
  self.assertIn(' %U',desktop_entry(ROOT));self.assertIn('image/png;',desktop_entry(ROOT))
class UiTests(unittest.TestCase):
 def test_controls_queue_and_photo_load(self):
  from PIL import Image
  from tests.test_profile_editor import UiTests
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui');pic=root/'image.png';Image.new('RGB',(800,400),'#45a982').save(pic)
   rows=json.dumps([{'uri':pic.as_uri(),'name':'Photo','kind':'photo'},{'uri':pic.as_uri(),'name':'Second','kind':'photo'}])
   UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:760;GoobaPlayer{id:p;anchors.fill:parent}}
 Component.onCompleted:{p.receive({preferences:{volume:.7,muted:false,rate:1,repeat:"off",shuffle:false,slideshowSeconds:5,queueVisible:true}});p.receive({queue:ROWS});}
 Timer{interval:200;running:true;onTriggered:{if(!p.isPhoto||p.current!==0)console.error("PHOTO_FAILED");p.advance(1);if(p.current!==1)console.error("NEXT_FAILED");p.move(1,-1);if(p.current!==0)console.error("MOVE_FAILED");p.remove(0);if(p.items.length!==1||p.current!==0)console.error("REMOVE_FAILED");p.preference("repeat","all");p.advance(1);if(p.current!==0)console.error("REPEAT_FAILED");p.angle=90;p.zoom=2;}}
 Timer{interval:500;running:true;onTriggered:Qt.quit()}
}'''.replace('ROWS',rows))

class PlaybackTests(unittest.TestCase):
 def test_video_seek_speed_advancement_and_audio_metadata(self):
  from tests.test_profile_editor import UiTests
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui');video=root/'video.mp4';music=root/'music.wav'
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x90:rate=30','-t','6','-c:v','libx264','-threads','1',str(video)],check=True,capture_output=True,timeout=20)
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','sine=frequency=440:sample_rate=48000','-t','2',str(music)],check=True,capture_output=True,timeout=20)
   rows=json.dumps([{'uri':video.as_uri(),'name':'Video','kind':'video'},{'uri':music.as_uri(),'name':'Music','kind':'music'}])
   UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import QtMultimedia
import "ui"
ShellRoot {
 property int phase:0
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:760;GoobaPlayer{id:p;audioEnabled:false;anchors.fill:parent}}
 Component.onCompleted:p.receive({queue:ROWS})
 Timer{interval:100;repeat:true;running:true;onTriggered:{
  if(phase===0&&p.player.duration>5000&&p.player.hasVideo){p.player.pause();p.seek(2000);p.preference("rate",2);phase=1;}
  else if(phase===1&&p.player.position>=1900){if(p.player.playbackRate!==2)console.error("SPEED_FAILED");p.player.position=5700;p.player.play();phase=2;}
  else if(phase===2&&p.current===1&&p.player.hasAudio&&p.player.duration>1900){p.player.pause();if(p.player.playbackState!==MediaPlayer.PausedState)console.error("PAUSE_FAILED");p.advance(1,true);if(p.current!==1)console.error("END_QUEUE_FAILED");console.log("REAL_PLAYBACK_PASSED");Qt.quit();}
  else if(phase===3&&p.player.mediaStatus===MediaPlayer.EndOfMedia){if(p.current!==1)console.error("END_QUEUE_FAILED");console.log("REAL_PLAYBACK_PASSED");Qt.quit();}
 }}
 Timer{interval:8000;running:true;onTriggered:{console.error("PLAYBACK_TIMEOUT_FAILED phase="+phase+" error="+p.notice);Qt.quit();}}
}'''.replace('ROWS',rows))

class BridgeTests(unittest.TestCase):
 def test_preferences_and_input_survive_backend_restart(self):
  from media_library import Bridge
  with tempfile.TemporaryDirectory() as d:
   bridge=Bridge(Path(d));seen=[];bridge.emit=seen.append
   bridge.handle({'op':'preferences','value':dict(DEFAULTS,volume=.35,rate=1.5)})
   with patch('media_mpris.Mpris',side_effect=RuntimeError('No bus')),patch.dict(os.environ,{'GOOBA_MEDIA_FILES':'[]'}):bridge.handle({'op':'init'})
   self.assertEqual(seen[0]['preferences']['volume'],.35);self.assertEqual(seen[0]['preferences']['rate'],1.5)
 def test_launcher_and_main_window_load(self):
  from tests.test_profile_editor import UiTests
  result=subprocess.run([str(ROOT/'bin/gooba-media'),'--help'],capture_output=True,text=True,timeout=5)
  self.assertEqual(result.returncode,0);self.assertIn('gooba-media',result.stdout)
  with tempfile.TemporaryDirectory() as d:
   root=Path(d)
   for name in ('ui','backend'):shutil.copytree(ROOT/name,root/name,ignore=shutil.ignore_patterns('__pycache__'))
   code=(ROOT/'media.qml').read_text();index=code.rfind('}');code=code[:index]+' Timer{interval:800;running:true;onTriggered:window.close()}\n'+code[index:]
   UiTests.run_qml(self,root,code)
   self.assertEqual(json.loads((root/'config/gooba-shell/media.json').read_text())['volume'],.7)
if __name__=='__main__':unittest.main()
