import asyncio,json,os,shutil,subprocess,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import AsyncMock,patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from audio_mixer import streams_from_json,change_stream
from special_workspaces import names,workspace_rows
from recording import Recorder
class MixerTests(unittest.IsolatedAsyncioTestCase):
    def sample(self):return json.dumps([{'index':10,'mute':False,'volume':{'front-left':{'value':32768},'front-right':{'value':32768}},'properties':{'object.serial':'900','application.name':'Browser'}}])
    async def test_parse_and_set_real_stream_volume(self):
        row=streams_from_json(self.sample())[0];self.assertEqual(row['volume'],.5)
        run=AsyncMock(side_effect=[(self.sample(),''),('','')])
        await change_stream({'op':'stream-volume','id':10,'serial':'900','value':.25},run)
        self.assertEqual(run.await_args.args,('pactl','set-sink-input-volume','10','16384'))
    async def test_stale_stream_identity_rejected(self):
        run=AsyncMock(return_value=(self.sample(),''))
        with self.assertRaises(ValueError):await change_stream({'op':'stream-mute','id':10,'serial':'old'},run)
        self.assertEqual(run.await_count,1)
class WorkspaceTests(unittest.TestCase):
    def test_names_and_window_membership(self):
        self.assertEqual(names('communication, music'),['communication','music'])
        for value in ('a,a','../../bad','x;shutdown'):
            with self.assertRaises(ValueError):names(value)
        rows=workspace_rows('music',[{'address':'0x1','title':'Player','workspace':{'name':'special:music'}},{'address':'0x2','workspace':{'name':'1'}}])
        self.assertEqual(rows[0]['windows'],[{'address':'0x1','title':'Player'}])
class RecorderTests(unittest.IsolatedAsyncioTestCase):
    async def test_owned_recorder_finalizes_on_stop(self):
        with tempfile.TemporaryDirectory() as d:
            future=asyncio.get_running_loop().create_future()
            class Fake:
                returncode=None
                async def wait(self):self.returncode=await future;return self.returncode
                def send_signal(self,s):future.set_result(0)
            proc=Fake();events=[];r=Recorder(Path(d),events.append)
            with patch('recording.shutil.which',return_value='/usr/bin/gpu-screen-recorder'),patch('recording.asyncio.create_subprocess_exec',AsyncMock(return_value=proc)) as spawn:
                await r.start('DP-1',True);r.path.write_bytes(b'test recording')
                with self.assertRaises(ValueError):await r.start('DP-2',False)
                self.assertIn('default_output',spawn.await_args.args)
                await r.stop();self.assertFalse(r.status()['active'])
                self.assertTrue(any('notice' in m for m in events))
    async def test_recorder_failure_is_reported(self):
        with tempfile.TemporaryDirectory() as d:
            class Failed:
                returncode=None
                async def wait(self):self.returncode=1;return 1
            events=[];r=Recorder(Path(d),events.append)
            with patch('recording.shutil.which',return_value='/bin/recorder'),patch('recording.asyncio.create_subprocess_exec',AsyncMock(return_value=Failed())):
                await r.start('DP-1',False);await r.task
                self.assertTrue(any('recordingError' in m for m in events))
class SlimeTests(unittest.TestCase):
    def test_all_six_expressions_use_current_accent(self):
        with tempfile.TemporaryDirectory() as d:
            palette=Path(d)/'gooba-shell/cache/palette.json';palette.parent.mkdir(parents=True);palette.write_text('{"accent":"#123456"}')
            outputs=[]
            for path in sorted((ROOT/'assets/slimes').glob('*.txt')):
                out=subprocess.check_output([str(ROOT/'bin/isle-fastfetch-logo'),path.stem],env=dict(os.environ,XDG_CONFIG_HOME=d),text=True)
                self.assertIn('\x1b[38;2;18;52;86m',out);outputs.append(out)
            self.assertEqual(len(set(outputs)),6)
class PanelTests(unittest.TestCase):
    def test_gamebar_mixer_workspaces_dock_settings_load(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow {visible:true;implicitWidth:900;implicitHeight:700;GameBar{anchors.fill:parent}}
 FloatingWindow {visible:true;implicitWidth:700;implicitHeight:600;Sound{anchors.fill:parent}}
 FloatingWindow {visible:true;implicitWidth:800;implicitHeight:600;SpecialWorkspaces{anchors.fill:parent}}
 FloatingWindow {visible:true;implicitWidth:1080;implicitHeight:760;Settings{anchors.fill:parent}}
 Component.onCompleted:{Store.section="Dock";Store.specialWorkspaces=[{name:"music",windows:[{address:"0x1",title:"Player"}]}];Store.audioStreams=[{id:1,serial:"2",name:"Browser",icon:"web-browser",volume:.5,muted:false}];Store.devices={audio:[{id:5,name:"Speakers",direction:"output",default:true}],wifi:[],bluetooth:[]}}
 Timer{interval:650;running:true;onTriggered:Qt.quit()}
}''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
            p=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            out=p.stdout+p.stderr;self.assertEqual(p.returncode,0,out);self.assertIn('Configuration Loaded',out)
            for e in ['ReferenceError','TypeError','Cannot assign','Binding loop','Failed to load']:self.assertNotIn(e,out)
