import json,os,shutil,sys,tempfile,unittest
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from core import Config
from profile_theme import set_brand_icon
from usage_alerts import UsageAlerts
from tests.test_profile_editor import UiTests


class UsageAlertTests(unittest.TestCase):
    def test_thresholds_cooldown_and_hysteresis(self):
        now=[1000.0]
        alerts=UsageAlerts(clock=lambda:now[0])
        prefs={'usageAlerts':False,'cpuThreshold':80,'memoryThreshold':85,'gpuThreshold':90,'diskThreshold':85,'alertCooldown':5}
        state={'cpu':95,'memory':90,'gpus':[{'name':'AMD GPU · card1','usage':96}],'disk':92}
        self.assertEqual(alerts.check(prefs,state),[])

        prefs['usageAlerts']=True
        fired=alerts.check(prefs,state)
        self.assertEqual({a['resource'] for a in fired},{'cpu','memory','gpu','disk'})
        # Within cooldown: no duplicates
        now[0]+=60.0
        self.assertEqual(alerts.check(prefs,state),[])
        # After cooldown: fires again
        now[0]+=250.0
        self.assertEqual(len(alerts.check(prefs,state)),4)
        # Drop CPU below hysteresis (80 - 5 = 75), keep others high
        state['cpu']=74
        self.assertEqual(alerts.check(prefs,state),[])
        # CPU spikes again immediately -> only CPU fires
        now[0]+=10.0
        state['cpu']=82
        again=alerts.check(prefs,state)
        self.assertEqual([a['resource'] for a in again],['cpu'])
        # Disabling clears state so re-enabling fires immediately
        prefs['usageAlerts']=False
        self.assertEqual(alerts.check(prefs,state),[])
        prefs['usageAlerts']=True
        self.assertEqual(len(alerts.check(prefs,state)),4)


class BrandAndConfigTests(unittest.TestCase):
    def test_brand_icon_and_alert_settings_validate_and_persist(self):
        with tempfile.TemporaryDirectory() as d:
            base=Path(d);cfg=Config(base/'settings.json')
            cfg.change('appearance.mainIcon','star')
            cfg.change('notifications.usageAlerts',True)
            cfg.change('notifications.cpuThreshold',80)
            cfg.change('notifications.memoryThreshold',85)
            cfg.change('notifications.gpuThreshold',90)
            cfg.change('notifications.diskThreshold',85)
            cfg.change('notifications.alertCooldown',10)
            loaded=Config(base/'settings.json').data
            self.assertEqual(loaded['appearance']['mainIcon'],'star')
            self.assertTrue(loaded['notifications']['usageAlerts'])
            self.assertEqual(loaded['notifications']['cpuThreshold'],80)
            self.assertEqual(loaded['notifications']['alertCooldown'],10)
            with self.assertRaises(ValueError):cfg.change('appearance.mainIcon','')
            with self.assertRaises(ValueError):cfg.change('appearance.mainIcon','../escape.png')
            with self.assertRaises(ValueError):cfg.change('notifications.cpuThreshold',10)
            with self.assertRaises(ValueError):cfg.change('notifications.alertCooldown',0)

    def test_custom_png_and_svg_brand_icon_import(self):
        with tempfile.TemporaryDirectory() as d:
            base=Path(d)
            png=base/'logo.png';Image.new('RGBA',(512,512),(120,160,240,200)).save(png)
            uri=set_brand_icon(base,png)
            self.assertTrue(uri.startswith('file://'))
            saved=base/'profile/brand-icon.png'
            self.assertTrue(saved.is_file())
            with Image.open(saved) as im:
                self.assertLessEqual(max(im.size),256)
                self.assertEqual(im.mode,'RGBA')
            svg=base/'logo.svg';svg.write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"></svg>')
            suri=set_brand_icon(base,svg)
            self.assertIn('brand-icon.svg',suri)
            self.assertTrue((base/'profile/brand-icon.svg').is_file())
            big=base/'big.svg';big.write_bytes(b'x'*(1_048_576+10))
            with self.assertRaises(ValueError):set_brand_icon(base,big)


class BrandAndAlertUiTests(unittest.TestCase):
    def test_logo_picker_brand_icon_and_usage_alert_notification(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
            png=root/'custom.png';Image.new('RGBA',(64,64),(200,120,255,255)).save(png)
            code='''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:780;Settings{id:settings;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:600;implicitHeight:460;AppearanceAssets{id:assets;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:600;implicitHeight:60;Bar{anchors.fill:parent}}
 Component.onCompleted:{
  assets.kind="brand";
  if(Store.brandIconName!=="isle" || Store.brandIconIsImage)console.error("DEFAULT_BRAND_FAILED");
  let c=JSON.parse(JSON.stringify(Store.config));
  c.appearance.mainIcon="star";
  c.notifications.usageAlerts=true;
  Store.receive({config:c});
  if(Store.brandIconName!=="star" || Store.brandIconIsImage)console.error("VECTOR_BRAND_FAILED");
  let c2=JSON.parse(JSON.stringify(Store.config));
  c2.appearance.mainIcon=CUSTOM_URI;
  Store.receive({config:c2});
  if(!Store.brandIconIsImage || String(Store.brandIconSource).indexOf("custom.png")<0)console.error("IMAGE_BRAND_FAILED");
  Store.receive({usageAlert:{id:-500001,app:"Gooba Shell",summary:"High CPU usage (95%)",body:"CPU usage reached 95% (limit: 90%).",icon:"cpu"}});
  if(!Store.banner || Store.banner.summary.indexOf("High CPU")<0)console.error("ALERT_BANNER_FAILED");
  settings.selectPage("Notifications");
 }
 Timer{interval:450;running:true;onTriggered:Qt.quit()}
}'''.replace('CUSTOM_URI',json.dumps(png.as_uri()))
            UiTests.run_qml(self,root,code)
