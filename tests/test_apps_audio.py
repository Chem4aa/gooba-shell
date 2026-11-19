import sys
from pathlib import Path
import unittest
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from apps import resolve_application
from audio_devices import parse_audio_devices

class AppsAudioTests(unittest.TestCase):
    def test_desktop_arguments_are_not_shell_commands(self):
        path='/tmp/apps/My editor; test.desktop'
        entry={'id':path,'title':'My editor'}
        self.assertEqual(resolve_application(path,[entry]),['gio','launch',path])
        self.assertEqual(resolve_application('My editor',[entry]),['gio','launch',path])
        with patch('apps.shutil.which',return_value=None):
            with self.assertRaises(ValueError):resolve_application('missing',[])
    def test_input_output_separation(self):
        rows=parse_audio_devices('''Audio
 ├─ Devices:
 │  1. Audio card
 ├─ Sinks:
 │ * 42. Speakers [vol: 0.50]
 │   43. Headphones [vol: 0.40]
 ├─ Sources:
 │ * 51. USB microphone [vol: 0.75]
 ├─ Streams:
 │  61. Browser
Video
 ├─ Sources:
 │ * 71. Camera
Settings
''')
        self.assertEqual([r['id'] for r in rows],[42,43,51])
        self.assertEqual([r['direction'] for r in rows],['output','output','input'])
        self.assertEqual([r['default'] for r in rows],[True,False,True])
        self.assertEqual(rows[2]['name'],'USB microphone')

    def test_panels_and_waveform_center(self):
        import os,shutil,subprocess,tempfile
        if not shutil.which('quickshell'):self.skipTest('Quickshell required')
        source=Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);shutil.copytree(source/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 width:1000;height:800;visible:true
 MediaBar{id:media;width:190;height:48}
 Sound{y:60;width:450;height:650}
 DefaultApps{x:460;y:60;width:530;height:650}
 function find(item,name){if(item.objectName===name)return item;for(let c of item.children || []){let found=find(c,name);if(found)return found;}return null;}
 function check(){
  for(let i=0;i<5;i++){
   let line=find(media,"soundwaveLine"+i);
   if(!line || Math.abs(line.mapToItem(media,0,line.height/2).y-24)>.01)throw new Error("Waveform center moved: "+i+" "+(line?line.mapToItem(media,0,line.height/2).y:"missing")+" media height "+media.height);
  }
 }
 Component.onCompleted:{
  let cfg=JSON.parse(JSON.stringify(Store.config));cfg.appearance.reducedMotion=true;Store.config=cfg;
  Store.devices={audio:[{id:1,name:"Speakers",direction:"output",default:true},{id:2,name:"Mic",direction:"input",default:true}],wifi:[],bluetooth:[]};
  Store.applications=[{id:"/usr/share/applications/kitty.desktop",title:"kitty"}];
  Store.audioLevels=[0,1,.2,.8,.5];
 }
 Timer{interval:100;running:true;onTriggered:{check();Store.audioLevels=[1,0,.9,.1,.2];}}
 Timer{interval:250;running:true;onTriggered:{try{check();console.log("PANELS_AND_WAVE_OK");}finally{Qt.quit();}}}
}
''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=directory,XDG_CONFIG_HOME=directory+'/config',XDG_CACHE_HOME=directory+'/cache',DBUS_SESSION_BUS_ADDRESS='unix:path='+directory+'/none')
            env.pop('WAYLAND_DISPLAY',None)
            result=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=10)
            output=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,output)
            self.assertIn('PANELS_AND_WAVE_OK',output)
            for message in ('ReferenceError','TypeError','Error:','Failed to load configuration'):self.assertNotIn(message,output)
