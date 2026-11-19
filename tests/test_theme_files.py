import json,sys,tempfile,subprocess,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from theme_files import write_theme_files
from core import palette
class ThemeTests(unittest.TestCase):
    def test_generates_independent_hypr_and_terminal_palette(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);p=palette('',accent='#b9a0f7')
            write_theme_files(root,root/'cache',p)
            lua=(root/'hypr/colors.lua').read_text()
            subprocess.run(['lua','-'],input='local s=(function() '+lua+' end)(); assert(s.primary=="b9a0f7"); assert(s.onPrimary=='+json.dumps(p['background'][1:])+')',text=True,check=True)
            seq=(root/'cache/theme/sequences.txt').read_text()
            self.assertIn('\x1b]11;'+p['background']+'\x1b\\',seq)
            self.assertEqual(seq.count('\x1b]4;'),16)
            self.assertIn('foreground='+p['text'][1:],(root/'cache/theme/foot.ini').read_text())
            p['accent']='#ff9988';write_theme_files(root,root/'cache',p)
            self.assertIn('ff9988',(root/'hypr/colors.lua').read_text())
