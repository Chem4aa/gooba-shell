import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
from core import Config, DEFAULTS, CATALOG, palette


class SlimeThemeConfigTests(unittest.TestCase):
    def test_theme_setting_defaults_persists_and_validates(self):
        self.assertEqual(DEFAULTS["appearance"]["theme"], "slime")
        row = next(r for r in CATALOG if r["key"] == "appearance.theme")
        self.assertEqual(row["options"], ["slime", "legacy"])
        self.assertEqual(row["optionLabels"], {"slime": "Slime", "legacy": "Legacy"})

        with tempfile.TemporaryDirectory() as d:
            cfg = Config(Path(d) / "settings.json")
            self.assertEqual(cfg.data["appearance"]["theme"], "slime")
            cfg.change("appearance.theme", "legacy")
            self.assertEqual(Config(Path(d) / "settings.json").data["appearance"]["theme"], "legacy")
            cfg.change("appearance.theme", "slime")
            self.assertEqual(Config(Path(d) / "settings.json").data["appearance"]["theme"], "slime")
            with self.assertRaises(ValueError):
                cfg.change("appearance.theme", "neon-invalid")

    def test_wallpaper_palette_derivation_preserved(self):
        pal = palette(None, mode="dark", accent="#55ccaa")
        self.assertEqual(pal["accent"], "#55ccaa")
        self.assertIn("background", pal)
        self.assertIn("card", pal)
        self.assertIn("border", pal)


@unittest.skipUnless(shutil.which("quickshell"), "Quickshell is required")
class SlimeThemeUiTests(unittest.TestCase):
    def test_slime_and_legacy_modes_wallpaper_attachment_metaballs_and_palette(self):
        with tempfile.TemporaryDirectory(prefix="isle-slime-test-") as directory:
            root = Path(directory)
            shutil.copytree(ROOT / "ui", root / "ui")
            (root / "check.qml").write_text(
                '''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 id:w; width:1280; height:800; visible:true
 Island { id:island; anchors.fill:parent; monitorName:"DP-1" }
 NotificationPopup { id:popup; anchors.fill:parent }
 Settings { id:settings; width:960; height:640; visible:true }
 SlimeToggle { id:tog; checked:false }
 SlimeWorkspaces { id:ws; monitorName:"DP-1" }
 SlimeNavRail { id:nav }
 function check(ok, msg){ if(!ok) console.error("SLIME_FAILED: " + msg); }
 function setTheme(mode){
  let c = JSON.parse(JSON.stringify(Store.config));
  c.appearance.theme = mode;
  c.appearance.reducedMotion = true;
  Store.receive({config: c});
 }
 Component.onCompleted: {
  Store.screenNames = ["DP-1"];
  Store.state = Object.assign({}, Store.state, {
   monitors: [{name:"DP-1", focused:true, activeWorkspace:{id:1}}]
  });
  Store.section = "Appearance";
  // 1. Default theme is Slime: persistent island bar stays visible on Home and EVERY panel!
  check(Store.slimeTheme === true, "default should be slimeTheme");
  Store.usage = {
   cpu: 18, memory: 42, memoryUsed: 13400000000, memoryTotal: 32000000000, memoryAvailable: 18600000000,
   swapUsed: 0, swapTotal: 0, cores: [{name:"cpu0", usage:18}],
   gpuDetails: [{id:"card0", name:"GPU", usage:15, vramTotal:8000000000, vramUsed:2000000000, temperature:46}],
   history: [{time:10, cpu:12, memory:40, gpus:{card0:10}}, {time:11, cpu:18, memory:42, gpus:{card0:15}}]
  };
  Store.weather = {
   place: "Lima, Peru", unit: "°C",
   current: {temperature_2m: 25, apparent_temperature: 28, relative_humidity_2m: 76, wind_speed_10m: 10, weather_code: 2},
   daily: {time: ["2026-12-06","2026-12-07","2026-12-08","2026-12-09","2026-12-10"], temperature_2m_max: [29,28,28,28,28], temperature_2m_min: [25,25,24,24,24], precipitation_probability_max: [6,4,6,8,4]}
  };
  for (let p of ["home", "tasks", "usage", "notifications", "calendar", "weather", "session", "wallpaper"]) {
   Store.open(p, "DP-1");
   check(Store.expanded === true && Store.panel === p, "failed opening panel " + p);
   check(island.anchorBar.visible === true, "island bar disappeared on panel " + p);
  }
  check(!Store.wallpaperOpen, "wallpaper should attach to island in slime mode");
  check(Store.isSecondaryPanel === true, "wallpaper must be a secondary panel");

  // 2. Dynamic wallpaper palette updates Store.accent & Store.colors live
  Store.receive({palette: {accent:"#44dd99", background:"#0f1b18", card:"#162823", text:"#eefaf6", muted:"#8eb3a8", border:"#2c4c43", mode:"dark"}});
  check(String(Store.accent).toLowerCase() === "#44dd99", "wallpaper accent did not propagate");

  // 3. Secondary panel switches keep meniscus active
  Store.open("sound", "DP-1");
  check(Store.isSecondaryPanel === true && Store.expanded, "sound secondary panel failed");
  Store.open("search", "DP-1");
  check(Store.isSecondaryPanel === true && Store.expanded, "search secondary panel failed");

  // 4. Workspace switch updates metaball workspace widget cleanly
  Store.state = Object.assign({}, Store.state, {
   monitors: [{name:"DP-1", focused:true, activeWorkspace:{id:4}}]
  });
  check(ws.activeIndex === 3, "SlimeWorkspaces activeIndex mismatch");
  tog.checked = true;

  // 5. Nearest-edge corner notifications work in top-right and bottom-left
  Store.notify({id:101, app:"Test", summary:"Corner", body:"Edge metaball", silent:true});
  check(popup.nearestEdge === "top", "top-right should drop from top edge");
  let c2 = JSON.parse(JSON.stringify(Store.config));
  c2.notifications.position = "bottom-left";
  c2.appearance.reducedMotion = true;
  Store.receive({config: c2});
  check(popup.nearestEdge === "bottom", "bottom-left should rise from bottom edge");

  // 6. Switch to Legacy mode: wallpaper opens as separate floating window
  setTheme("legacy");
  check(Store.slimeTheme === false, "legacy switch failed");
  Store.open("wallpaper", "DP-1");
  check(Store.wallpaperOpen === true && !Store.expanded, "legacy wallpaper should open floating window");
  Store.wallpaperOpen = false;
  setTheme("slime");
  check(Store.slimeTheme === true, "switch back to slime failed");
  console.log("SLIME_THEME_OK");
 }
 Timer { interval:450; running:true; onTriggered:Qt.quit() }
}
'''
            )
            env = dict(
                os.environ,
                QT_QPA_PLATFORM="offscreen",
                QT_QUICK_BACKEND="software",
                XDG_RUNTIME_DIR=directory,
                XDG_CACHE_HOME=directory + "/cache",
                XDG_CONFIG_HOME=directory + "/config",
                DBUS_SESSION_BUS_ADDRESS="unix:path=" + directory + "/no-bus",
            )
            env.pop("WAYLAND_DISPLAY", None)
            result = subprocess.run(
                ["quickshell", "--no-color", "-p", str(root / "check.qml")],
                env=env,
                capture_output=True,
                text=True,
                timeout=15,
            )
            log = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, log)
            self.assertIn("SLIME_THEME_OK", log)
            for err in ("SLIME_FAILED", "ReferenceError", "TypeError", "Binding loop", "Failed to load configuration"):
                self.assertNotIn(err, log)


if __name__ == "__main__":
    unittest.main()
