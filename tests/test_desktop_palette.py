import copy,json,os,subprocess,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from core import palette
from theme_files import write_theme_files
from desktop_palette import openrgb_profile

class DesktopPaletteTests(unittest.TestCase):
 def test_rgb_keeps_zones_and_uses_correct_channel_order(self):
  template={'profile_version':6,'plugins':{'OpenRGB Effects Plugin':{'Effects':[{'EffectClassName':'StarryNight','ControllerZones':[{'zone_idx':3}],'CustomSettings':{'starDensity':90}}]}}}
  original=copy.deepcopy(template)
  result=json.loads(openrgb_profile(template,{'accent':'#123456','background':'#abcdef'}))
  effect=result['plugins']['OpenRGB Effects Plugin']['Effects'][0]
  self.assertEqual(effect['CustomSettings']['starColors'],[0x563412])
  self.assertEqual(effect['CustomSettings']['backgroundColors'],0xefcdab)
  self.assertEqual(effect['CustomSettings']['starDensity'],90)
  self.assertEqual(effect['ControllerZones'],[{'zone_idx':3}])
  self.assertEqual(template,original)
 def test_zsh_hook_reload_and_other_session_isolation(self):
  with tempfile.TemporaryDirectory() as d:
   config=Path(d)/'gooba-shell';cache=config/'cache'
   write_theme_files(config,cache,palette('',accent='#123456'))
   first=(cache/'theme/zsh-colors.zsh').read_text()
   write_theme_files(config,cache,palette('',accent='#abcdef'))
   new=Path(d)/'new.zsh';new.write_text((cache/'theme/zsh-colors.zsh').read_text())
   (cache/'theme/zsh-colors.zsh').write_text(first)
   env=dict(os.environ,XDG_CONFIG_HOME=d,HYPRLAND_INSTANCE_SIGNATURE='test')
   hook=ROOT/'config/zsh/gooba.zsh'
   script='''typeset -A ZSH_HIGHLIGHT_STYLES FAST_HIGHLIGHT_STYLES
FAST_THEME_NAME=test-
source "$1"
[[ $AGNOSTER_DIR_BG == '#123456' ]] || exit 1
[[ $FAST_HIGHLIGHT_STYLES[test-command] == 'fg=#123456' ]] || exit 2
cp "$2" "$XDG_CONFIG_HOME/gooba-shell/cache/theme/zsh-colors.zsh"
_gooba_prompt_palette
[[ $AGNOSTER_DIR_BG == '#abcdef' ]] || exit 3
source "$1"
[[ ${(M)#precmd_functions:#_gooba_prompt_palette} == 1 ]] || exit 4
'''
   subprocess.run(['zsh','-f','-c',script,'test',str(hook),str(new)],env=env,check=True)
   env.pop('HYPRLAND_INSTANCE_SIGNATURE');env.pop('GOOBA_SHELL_THEME',None)
   subprocess.run(['zsh','-f','-c','source "$1"; (( ! ${+AGNOSTER_DIR_BG} ))','test',str(hook)],env=env,check=True)
 def test_profile_generation_is_optional_and_updates(self):
  with tempfile.TemporaryDirectory() as d:
   config=Path(d);cache=config/'cache';p=palette('',accent='#123456')
   write_theme_files(config,cache,p)
   self.assertFalse((cache/'theme/Gooba Shell.json').exists())
   (config/'openrgb').mkdir();(config/'openrgb/template.json').write_text('{"profile_version":6}')
   write_theme_files(config,cache,p)
   self.assertEqual(json.loads((cache/'theme/Gooba Shell.json').read_text())['profile_name'],'Gooba Shell')
