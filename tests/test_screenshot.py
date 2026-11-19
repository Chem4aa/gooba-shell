import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ScreenshotTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.tools = self.root/'bin'
        self.tools.mkdir()
        for name in ('grim', 'slurp', 'wl-copy', 'xdg-user-dir', 'notify-send','hyprctl','quickshell'):
            path = self.tools/name
            path.write_text('#!'+sys.executable+'\n'+'''import json, os, sys
from pathlib import Path
root=Path(os.environ['HOME'])
name=Path(sys.argv[0]).name
with (root/'calls').open('a') as log: log.write(json.dumps([name]+sys.argv[1:])+'\\n')
if name=='hyprctl':
    print(json.dumps([{'name':'DP-1','x':-100,'y':20}]))
elif name=='quickshell':
    import time
    if sys.argv[1]=='ipc':
        if sys.argv[-1]=='hide':sys.exit(0)
        if not os.environ.get('WARM'):sys.exit(1)
        Path(json.loads(sys.argv[-1])['ready']).write_text('ready');sys.exit(0)
    Path(os.environ['ISLE_CAPTURE_READY']).write_text('ready')
    time.sleep(30)
elif name=='slurp':
    if os.environ.get('CANCEL'): sys.exit(1)
    print('-100,20 640x480')
elif name=='grim':
    if os.environ.get('FAIL_CAPTURE'): sys.exit(1)
    from PIL import Image
    import io
    out=io.BytesIO();Image.new('RGB',(1000,800),'red').save(out,format='PPM' if 'ppm' in sys.argv else 'PNG')
    if sys.argv[-1]=='-':sys.stdout.buffer.write(out.getvalue())
    else:Path(sys.argv[-1]).write_bytes(out.getvalue())
elif name=='wl-copy': (root/'clipboard').write_bytes(sys.stdin.buffer.read())
elif name=='xdg-user-dir': print(root/'My Pictures')
''')
            path.chmod(0o755)
        self.env = dict(os.environ, HOME=str(self.root), XDG_RUNTIME_DIR=str(self.root),
                        XDG_CACHE_HOME=str(self.root/'cache'), PATH=str(self.tools))

    def run_capture(self, *args, **extra):
        return subprocess.run([sys.executable,str(ROOT/'bin/isle-screenshot'),*args],
                              env=dict(self.env,**extra),capture_output=True,text=True,timeout=10)

    def test_region_saves_and_copies_with_paths_containing_spaces(self):
        result = self.run_capture()
        self.assertEqual(result.returncode,0,result.stderr)
        image = Path(result.stdout.strip())
        self.assertEqual(image.parent,self.root/'My Pictures/Screenshots')
        self.assertEqual(image.read_bytes(),(self.root/'clipboard').read_bytes())
        calls = [json.loads(line) for line in (self.root/'calls').read_text().splitlines()]
        self.assertEqual(sum(c[0]=='grim' for c in calls),1)
        self.assertLess(next(i for i,c in enumerate(calls) if c[0]=='grim'),next(i for i,c in enumerate(calls) if c[0]=='slurp'))
        from PIL import Image
        with Image.open(image) as frame:self.assertEqual(frame.size,(640,480));self.assertEqual(frame.getpixel((0,0)),(255,0,0))
        self.assertTrue(any('string:x-obsidian-screenshot:'+str(image) in c for c in calls))
        self.assertEqual(list(image.parent.glob('.capture-*')),[])

    def test_escape_never_captures_or_changes_clipboard(self):
        result = self.run_capture(CANCEL='1')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertFalse((self.root/'clipboard').exists())
        self.assertFalse((self.root/'My Pictures').exists())
        self.assertEqual(list(self.root.glob('obsidian-isle-capture-*/frame-*')),[])

    def test_failed_capture_leaves_no_image_or_clipboard(self):
        result = self.run_capture(FAIL_CAPTURE='1')
        self.assertNotEqual(result.returncode,0)
        self.assertFalse((self.root/'clipboard').exists())
        self.assertFalse((self.root/'My Pictures/Screenshots').exists())

    def test_full_capture_skips_selector(self):
        result = self.run_capture('--full')
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertNotIn('slurp',(self.root/'calls').read_text())

    def test_running_shell_reuses_overlay(self):
        result=self.run_capture(WARM='1')
        self.assertEqual(result.returncode,0,result.stderr)
        calls=[json.loads(line) for line in (self.root/'calls').read_text().splitlines()]
        quick=[c for c in calls if c[0]=='quickshell']
        self.assertTrue(quick)
        self.assertTrue(all(c[1]=='ipc' for c in quick))
        self.assertEqual(quick[-1][-1],'hide')
        self.assertTrue(any(c[:5]==['grim','-s','1','-t','ppm'] for c in calls))
