import copy,json,os,shutil,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
import appearance,social
from core import DEFAULTS,Config
from tests.test_profile_editor import UiTests

class AssetsTests(unittest.TestCase):
 def test_real_cursor_previews_and_installed_assets(self):
  with tempfile.TemporaryDirectory() as d:
   data=appearance.catalog(Path(d))
   self.assertTrue(data['fonts']);self.assertTrue(data['icons']);self.assertTrue(data['cursors'])
   paths=[p for c in data['cursors'] for p in c['previews'] if p]
   self.assertTrue(paths)
   from urllib.parse import unquote,urlparse
   with Image.open(unquote(urlparse(paths[0]).path)) as im:
    self.assertEqual(im.mode,'RGBA');self.assertGreater(im.getextrema()[3][1],0)
   appearance.validate_selection('appearance.cursorTheme',data['cursors'][0]['id'],Path(d))
   with self.assertRaises(ValueError):appearance.validate_selection('appearance.iconTheme','../../not-a-theme',Path(d))
 def test_preferences_and_launch_environment(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);prefs=copy.deepcopy(DEFAULTS['appearance']);prefs.update(iconTheme='Papirus',cursorTheme='test-cursor',cursorSize=32)
   with patch.object(appearance,'icon_map',return_value={'folder':'file:///test.svg'}):
    result=appearance.write_preferences(base,prefs,[])
   self.assertEqual(json.loads((base/'cache/theme/icons.json').read_text()),result)
   (base/'settings.json').write_text(json.dumps({'appearance':prefs}))
   original={'TEST':'keep'};env=appearance.launch_environment(base,original)
   self.assertEqual(env['XCURSOR_SIZE'],'32');self.assertEqual(env['XCURSOR_THEME'],'test-cursor');self.assertEqual(original,{'TEST':'keep'})
 def test_config_persists_new_appearance_options(self):
  with tempfile.TemporaryDirectory() as d:
   config=Config(Path(d)/'settings.json');config.change('appearance.iconTheme','Papirus');config.change('appearance.cursorSize',36)
   loaded=Config(config.path);self.assertEqual(loaded.data['appearance']['iconTheme'],'Papirus');self.assertEqual(loaded.data['appearance']['cursorSize'],36)
   with self.assertRaises(ValueError):config.change('appearance.cursorSize',1000)
 def test_social_only_matches_supported_apps(self):
  apps=[{'id':'/usr/share/applications/discord.desktop','title':'Discord'}]
  windows=[{'class':'discord','address':'0x1'},{'class':'browser','title':'Discord article','address':'0x2'}]
  self.assertEqual(social.client('discord',apps),apps[0]);self.assertIsNone(social.client('teams',apps))
  self.assertEqual(social.window('discord',windows)['address'],'0x1')
  self.assertIsNone(social.window('discord',windows[1:]));self.assertTrue(social.rows(apps,windows)[0]['running'])

class AppearanceUiTests(unittest.TestCase):
 run_qml=UiTests.run_qml
 def test_grouped_settings_and_graphical_pickers(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   self.run_qml(root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1200;implicitHeight:850;Settings{id:settings;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:600;implicitHeight:460;AppearanceAssets{id:assets;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:300;implicitHeight:440;SocialPanel{anchors.fill:parent}}
 Component.onCompleted:{Store.section="Appearance";Store.appearanceAssets={icons:[{id:"Adwaita",name:"Adwaita",previews:[]}],cursors:[{id:"test",name:"Test",previews:[]}],fonts:[{id:"sans-serif",name:"Sans Serif"}]};if(settings.groups.length!==7)console.error("GROUP_COUNT_FAILED");for(let section of settings.sections){if(!settings.groups.some(g=>g.pages.indexOf(section.name)>=0))console.error("MISSING_PAGE_FAILED");}}
 Timer{interval:100;running:true;onTriggered:{assets.kind="fonts";settings.selectPage("Displays");}}
 Timer{interval:200;running:true;onTriggered:{assets.kind="cursors";settings.selectPage("Sound");}}
 Timer{interval:300;running:true;onTriggered:settings.selectPage("Appearance")}
 Timer{interval:600;running:true;onTriggered:Qt.quit()}
}''')
 def test_overlay_components_load(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   p=root/'ui/GameOverlay.qml';s=p.read_text().replace('PanelWindow {','FloatingWindow {').replace(' screen:modelData','').replace(' anchors{left:true;right:true;top:true;bottom:true}',' implicitWidth:1600;implicitHeight:900').replace('exclusionMode:ExclusionMode.Ignore','')
   s='\n'.join(line for line in s.splitlines() if 'WlrLayershell.' not in line and 'HyprlandFocusGrab{' not in line);p.write_text(s)
   self.run_qml(root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot{GameOverlay{modelData:({name:"test"})}Component.onCompleted:{Store.dashboardMonitor="test";Store.gameOpen=true;}Timer{interval:600;running:true;onTriggered:Qt.quit()}}''')
