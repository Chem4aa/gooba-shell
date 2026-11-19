import asyncio,json,os,shutil,subprocess,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import AsyncMock
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from gaming import GameEffects
from notepad import Notes
from app_launch import launch_plan
class NotesTests(unittest.TestCase):
    def test_draft_survives_restart_and_save_preserves_text(self):
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d);n=Notes(folder/'notes');text='Hello\n你好\n'
            n.remember({'text':text});self.assertEqual(Notes(folder/'notes').current()['text'],text)
            target=folder/'note.txt';saved=n.save({'text':text,'path':str(target)})
            self.assertEqual(target.read_text(),text);self.assertEqual(n.open(target)['revision'],saved['revision'])
            n.save({'text':'edited','path':str(target),'revision':saved['revision']})
            self.assertEqual(target.read_text(),'edited')
    def test_external_changes_and_existing_files_are_protected(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'note.txt';p.write_text('original');n=Notes(Path(d)/'draft')
            with self.assertRaises(ValueError):n.save({'path':str(p),'text':'overwrite'})
            opened=n.open(p);p.write_text('external change')
            with self.assertRaises(ValueError):n.save(dict(opened,text='overwrite'))
            self.assertEqual(p.read_text(),'external change')
    def test_binary_and_large_files_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'binary';p.write_bytes(b'a\0b');n=Notes(Path(d)/'draft')
            with self.assertRaises(ValueError):n.open(p)
            with self.assertRaises(ValueError):n.remember({'text':'a'*(1024*1024+1)})
class GameTests(unittest.IsolatedAsyncioTestCase):
    async def test_restore_actual_options_and_no_repeated_writes(self):
        with tempfile.TemporaryDirectory() as d:
            game=GameEffects(Path(d)/'effects.json');run=AsyncMock(side_effect=[('{"int":1}',''),('{"int":0}',''),('{"int":1}',''),('',''),('','')])
            await game.apply(True,run);await game.apply(True,run);self.assertEqual(run.await_count,4)
            await game.apply(False,run)
            restored=run.await_args.args[-1]
            self.assertIn('blur={enabled=true}',restored)
            self.assertIn('shadow={enabled=false}',restored)
            self.assertFalse(game.path.exists())
    async def test_recover_saved_options_after_crash(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'effects.json';p.write_text('{"animations.enabled": true}')
            game=GameEffects(p);run=AsyncMock(return_value=('',''));await game.apply(False,run)
            self.assertIn('true',run.await_args.args[-1]);self.assertFalse(p.exists())
    async def test_failed_snapshot_changes_nothing(self):
        with tempfile.TemporaryDirectory() as d:
            game=GameEffects(Path(d)/'effects.json');run=AsyncMock(return_value=('','no compositor'))
            with self.assertRaises(ValueError):await game.apply(True,run)
            self.assertFalse(game.path.exists());self.assertEqual(run.await_count,1)
class LauncherTests(unittest.TestCase):
    def test_kitty_normal_tiling_and_isolated_theme(self):
        env={'XDG_CONFIG_HOME':'/tmp/settings','XDG_DATA_DIRS':'/usr/share'}
        cmd,new=launch_plan('/usr/share/applications/kitty.desktop','terminal',Path('/tmp/settings/gooba-shell'),env)
        self.assertIn('remember_window_size=no',cmd);self.assertEqual(cmd[1:3],['--start-as','normal'])
        self.assertEqual(cmd[cmd.index('--config')+1],'/tmp/settings/kitty/kitty.conf')
        self.assertEqual(new['GTK_THEME'],'Gooba');self.assertNotIn('GTK_THEME',env)
    def test_notepad_is_builtin(self):
        cmd,_=launch_plan('gooba-notepad','notepad',Path('/tmp/gooba'))
        self.assertEqual(cmd[-2:],['panel','notepad'])
class NewUiTests(unittest.TestCase):
    def test_notepad_and_game_settings_load(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:900;implicitHeight:660;Notepad{anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:1080;implicitHeight:760;Settings{anchors.fill:parent}}
 Component.onCompleted:{Store.noteOpen=true;Store.note={text:"Recovered draft",path:"",revision:"",savedText:""};Store.section="Game mode";Store.config.gaming.enabled=true}
 Timer{interval:600;running:true;onTriggered:Qt.quit()}
}''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
            proc=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            out=proc.stdout+proc.stderr;self.assertEqual(proc.returncode,0,out);self.assertIn('Configuration Loaded',out)
            for error in ['ReferenceError','TypeError','Failed to load','Cannot assign','not a type']:self.assertNotIn(error,out)
