import subprocess,tempfile,sys,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class InstallTests(unittest.TestCase):
 def test_install_restore_and_preserve_later_edits(self):
  with tempfile.TemporaryDirectory() as d:
   home=Path(d);hypr=home/'.config/hypr';hypr.mkdir(parents=True);config=hypr/'hyprland.lua';config.write_text('-- existing user config\n')
   bin=home/'.local/bin';bin.mkdir(parents=True);(bin/'isle').write_text('old executable')
   cmd=[sys.executable,str(ROOT/'install.py'),'--home',d]
   subprocess.run(cmd+['--integrate'],check=True,capture_output=True)
   self.assertTrue((bin/'isle').is_symlink());self.assertIn('dofile(',config.read_text())
   self.assertIn('hl.unbind("SUPER + SHIFT + S")',(hypr/'obsidian-isle.lua').read_text())
   self.assertIn('hl.unbind("Print")',(hypr/'obsidian-isle.lua').read_text())
   self.assertIn('bin/isle-screenshot',(hypr/'obsidian-isle.lua').read_text())
   # Execute the generated integration: parsing must register startup, not launch
   # a Wayland client before the compositor's display exists.
   import json
   harness='''
local startup
local commands = {}
hl = {
 on = function(event, fn) assert(event == "hyprland.start"); startup = fn end,
 exec_cmd = function(cmd) table.insert(commands, cmd) end,
 bind = function(...) end, unbind = function(...) end, layer_rule = function(...) end, window_rule = function(...) end, config = function(...) end, workspace_rule = function(...) end,
 dsp = { exec_cmd = function(cmd) return function() end end }
}
dofile(PATH)
assert(#commands == 0, "shell launched during config parsing")
assert(startup, "missing startup hook")
startup()
assert(#commands == 1 and commands[1]:find("/bin/isle"), "missing shell launch")
'''.replace('PATH',json.dumps(str(hypr/'obsidian-isle.lua')))
   subprocess.run(['lua','-'],input=harness,text=True,check=True,capture_output=True)
   self.assertIn('bindr = , Print, exec,',(hypr/'obsidian-isle.conf').read_text())
   self.assertTrue((home/'.config/gooba-shell/app/bin/isle-screenshot').stat().st_mode & 0o111)
   with config.open('a') as f:f.write('-- later user edit\n')
   subprocess.run(cmd+['--uninstall'],check=True,capture_output=True)
   self.assertEqual((bin/'isle').read_text(),'old executable');self.assertEqual(config.read_text(),'-- existing user config\n-- later user edit\n')
 def test_failed_integration_rolls_back(self):
  with tempfile.TemporaryDirectory() as d:
   result=subprocess.run([sys.executable,str(ROOT/'install.py'),'--home',d,'--integrate'],capture_output=True)
   self.assertNotEqual(result.returncode,0);self.assertFalse((Path(d)/'.config/gooba-shell/app').exists())
if __name__=='__main__':unittest.main()
