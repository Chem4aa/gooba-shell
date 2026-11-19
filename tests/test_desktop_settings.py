import copy,json,os,shutil,subprocess,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from core import Config,DEFAULTS,CATALOG,validate
from desktop_settings import desktop_config,LAYOUTS,settings_catalog
class DesktopSettingsTests(unittest.TestCase):
    def test_generated_lua_preserves_keyboard_and_pointer_together(self):
        cfg=copy.deepcopy(DEFAULTS);cfg['windows']['outerGap']=31;cfg['windows']['singleGap']=42
        code=desktop_config(cfg)
        harness='''local calls=0
hl={config=function(c)
assert(c.input.kb_layout=="us,latam")
assert(c.input.kb_options=="grp:alt_shift_toggle")
assert(c.input.sensitivity==-0.5 and c.input.accel_profile=="flat")
assert(c.input.touchpad.tap_to_click==true)
assert(c.general.gaps_out==31)
end,workspace_rule=function(c) assert(c.gaps_out==42);calls=calls+1 end}
'''
        subprocess.run(['lua','-'],input=harness+code+'assert(calls==2)',text=True,check=True)
    def test_mouse_and_gap_updates_do_not_reset_keyboard_layout(self):
        for section in ('pointer','windows'):
            code=desktop_config(DEFAULTS,[section])
            self.assertNotIn('kb_layout',code)
        self.assertNotIn('workspace_rule',desktop_config(DEFAULTS,['pointer']))

    def test_invalid_input_does_not_replace_saved_configuration(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'settings.json';c=Config(path);c.replace(c.data);old=path.read_text()
            for key,value in [('keyboard.primary','not-a-layout'),('keyboard.primaryVariant','not-a-variant'),('pointer.sensitivity',2),('windows.innerGap',-1),('windows.borderSize',1.5)]:
                with self.assertRaises(ValueError):c.change(key,value)
                self.assertEqual(path.read_text(),old)
    def test_new_preferences_persist_and_old_configuration_upgrades(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'settings.json';old=copy.deepcopy(DEFAULTS)
            for k in ('keyboard','pointer','windows'):old.pop(k)
            path.write_text(json.dumps(old));c=Config(path)
            c.change('keyboard.primaryVariant','intl');c.change('pointer.scrollSpeed',1.7);c.change('windows.innerGap',9)
            loaded=Config(path);self.assertEqual(loaded.data['keyboard']['primaryVariant'],'intl');self.assertEqual(loaded.data['windows']['innerGap'],9)
    def test_layout_variants_follow_selected_layout_and_disable_switching(self):
        cfg=copy.deepcopy(DEFAULTS);cfg['keyboard']['primary']='de';cfg['keyboard']['secondary']='none'
        rows=settings_catalog(CATALOG,cfg);row=next(r for r in rows if r['key']=='keyboard.primaryVariant')
        self.assertEqual(row['options'],LAYOUTS['de']['variants'])
        self.assertIn('kb_options=""',desktop_config(cfg))
    def test_every_setting_has_explanatory_help(self):
        for row in CATALOG:
            self.assertGreater(len(row['description']),35,row['key'])
            self.assertNotEqual(row['description'],'Changes apply immediately and are saved automatically.')
    @unittest.skipUnless(shutil.which('xkbcli'),'XKB compiler required')
    def test_saved_default_keyboard_compiles(self):
        subprocess.run(['xkbcli','compile-keymap','--test','--layout','us,latam','--variant',',','--options','grp:alt_shift_toggle'],check=True,capture_output=True)
    def test_new_settings_sections_load(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow {visible:true;implicitWidth:1080;implicitHeight:760;Settings{anchors.fill:parent}}
 Component.onCompleted:Store.section="Keyboard"
 Timer{interval:250;running:true;onTriggered:Store.section="Mouse & touchpad"}
 Timer{interval:500;running:true;onTriggered:Store.section="Windows"}
 Timer{interval:750;running:true;onTriggered:Qt.quit()}
}''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
            p=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            out=p.stdout+p.stderr;self.assertEqual(p.returncode,0,out);self.assertIn('Configuration Loaded',out)
            for err in ['ReferenceError','TypeError','Failed to load','Binding loop','Cannot assign']:self.assertNotIn(err,out)

class DesktopApplyTests(unittest.IsolatedAsyncioTestCase):
    async def test_persist_offline_apply_on_connect_and_reapply_after_reload(self):
        import service
        from unittest.mock import AsyncMock,patch
        from types import SimpleNamespace
        with tempfile.TemporaryDirectory() as d:
            s=service.Service.__new__(service.Service)
            s.config=SimpleNamespace(data=copy.deepcopy(DEFAULTS));s.desktop_signature=None;s.state={'compositorConnected':False}
            run=AsyncMock(return_value=('',''))
            with patch.object(service,'CONFIG',Path(d)),patch.object(service,'run',run):
                await s.desktop_preferences()
                self.assertTrue((Path(d)/'hypr/preferences.lua').exists());run.assert_not_awaited()
                s.state['compositorConnected']=True
                await s.desktop_preferences();await s.desktop_preferences()
                self.assertEqual(run.await_count,1)
                self.assertEqual(run.await_args.args[:2],('hyprctl','eval'))
                s.desktop_signature=None;await s.desktop_preferences()
                self.assertEqual(run.await_count,2)
