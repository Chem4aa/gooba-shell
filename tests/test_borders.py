import asyncio,json,subprocess,sys,unittest
from pathlib import Path
from unittest.mock import AsyncMock,patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from borders import border_config

class BorderTests(unittest.TestCase):
    def test_palette_is_valid_lua_and_colors_all_window_states(self):
        code=border_config({'accent':'#ea85bf','border':'#533c49'})
        harness='''hl={config=function(c)
assert(c.general.col.active_border=="rgba(ea85bfff)")
assert(c.general.col.inactive_border=="rgba(533c49ff)")
assert(c.group.col.border_locked_active==c.general.col.active_border)
assert(c.group.col.border_inactive==c.general.col.inactive_border)
end}
'''
        subprocess.run(['lua','-'],input=harness+code,text=True,check=True,capture_output=True)
    def test_invalid_color_cannot_become_lua(self):
        with self.assertRaises(ValueError):border_config({'accent':'invalid','border':'#112233'})
