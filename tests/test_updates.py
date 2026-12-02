import asyncio,hashlib,io,json,sys,tarfile,tempfile,unittest,shutil
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
import updates
from core import DEFAULTS,Config

def metadata(tag='v0.2.0'):
 name='gooba-shell-'+tag+'.tar.gz'
 return {'tag_name':tag,'assets':[{'name':n,'browser_download_url':'https://github.com/'+updates.REPO+'/releases/download/'+tag+'/'+n} for n in (name,name+'.sha256')]}
def archive(extra=None):
 out=io.BytesIO()
 with tarfile.open(fileobj=out,mode='w:gz') as tar:
  for name in updates.REQUIRED:
   data=b'0.2.0\n' if name=='VERSION' else b''
   m=tarfile.TarInfo('gooba-shell/'+name);m.size=len(data);tar.addfile(m,io.BytesIO(data))
  if extra:tar.addfile(extra)
 return out.getvalue()
class UpdateTests(unittest.TestCase):
 def test_versions_and_assets(self):
  self.assertLess(updates.version('0.1.0-dev'),updates.version('v0.1.0'))
  self.assertTrue(updates.release(metadata(),'0.1.0')['installable'])
  self.assertFalse(updates.release(metadata(),'0.3.0')['available'])
  self.assertFalse(updates.release({'tag_name':'v0.2.0'},'0.1.0')['installable'])
  with self.assertRaises(ValueError):updates.release(dict(metadata(),prerelease=True),'0.1.0')
  data=metadata();data['assets'][0]['browser_download_url']='https://github.com/other/repo/file'
  with self.assertRaises(ValueError):updates.release(data,'0.1.0')
 def test_traversal_and_symlink_escape(self):
  for name,target in [('gooba-shell/../../escape',None),('gooba-shell/escape','../../outside')]:
   with self.subTest(name=name),tempfile.TemporaryDirectory() as d:
    m=tarfile.TarInfo(name)
    if target:m.type=tarfile.SYMTYPE;m.linkname=target
    path=Path(d)/'a.tar.gz';path.write_bytes(archive(m))
    with self.assertRaises(ValueError):updates.unpack(path,Path(d)/'out','v0.2.0')
 def test_relative_cursor_link(self):
  with tempfile.TemporaryDirectory() as d:
   m=tarfile.TarInfo('gooba-shell/cursor');m.type=tarfile.SYMTYPE;m.linkname='shell.qml'
   path=Path(d)/'a.tar.gz';path.write_bytes(archive(m));updates.unpack(path,Path(d)/'out','v0.2.0')
   self.assertTrue((Path(d)/'out/cursor').is_symlink())
 def install_fixture(self,base,data,bad_hash=False):
  (base/'app').mkdir();(base/'app/VERSION').write_text('0.1.0');(base/'app/old').write_text('old')
  (base/'install.json').write_text('{}');(base/'settings.json').write_text('{"custom":true}')
  info=updates.release(metadata(),'0.1.0')
  def fetch(url,limit):return (('0'*64 if bad_hash else hashlib.sha256(data).hexdigest()).encode() if url.endswith('.sha256') else data)
  with patch.object(updates,'check',return_value=info),patch.object(updates,'fetch',side_effect=fetch):return updates.install(base,'v0.2.0')
 def test_install_preserves_settings_and_backup(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);result=self.install_fixture(base,archive())
   self.assertEqual((base/'settings.json').read_text(),'{"custom":true}')
   self.assertEqual((Path(result['backup'])/'app/old').read_text(),'old')
   self.assertEqual(updates.installed(base/'app'),'0.2.0')
 def test_bad_hash_preserves_app(self):
  with tempfile.TemporaryDirectory() as d:
   with self.assertRaises(ValueError):self.install_fixture(Path(d),archive(),True)
   self.assertEqual((Path(d)/'app/old').read_text(),'old')
 def test_failed_exchange_preserves_app(self):
  with tempfile.TemporaryDirectory() as d,patch.object(updates,'exchange',side_effect=OSError('failed')):
   with self.assertRaises(OSError):self.install_fixture(Path(d),archive())
   self.assertEqual((Path(d)/'app/old').read_text(),'old')
 def test_check_default_and_persistence(self):
  self.assertTrue(DEFAULTS['updates']['automatic'])
  with tempfile.TemporaryDirectory() as d:
   c=Config(Path(d)/'settings.json');c.change('updates.automatic',False)
   self.assertFalse(Config(c.path).data['updates']['automatic'])
class ScheduleTests(unittest.IsolatedAsyncioTestCase):
 async def test_daily_checks_respect_opt_out(self):
  for enabled,recent,expected in ((False,False,0),(True,False,1),(True,True,0)):
   with self.subTest(enabled=enabled,recent=recent),tempfile.TemporaryDirectory() as d:
    c=Config(Path(d)/'settings.json');c.change('updates.automatic',enabled)
    worker=updates.Updates(Path(d),c,lambda event:None)
    if recent:worker.last=updates.time.time()
    calls=0
    async def sleep(delay):
     nonlocal calls
     calls+=1
     if calls>1:raise asyncio.CancelledError()
    with patch.object(updates.asyncio,'sleep',side_effect=sleep),patch.object(worker,'start') as start:
     with self.assertRaises(asyncio.CancelledError):await worker.loop()
     self.assertEqual(start.call_count,expected)
     if expected:start.assert_called_once_with('check')
class UiTests(unittest.TestCase):
 def test_update_panel_loads(self):
  from tests.test_profile_editor import UiTests
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot { FloatingWindow { width:700; height:700; UpdatePanel { width:650 } } Timer { interval:300; running:true; onTriggered:Qt.quit() } }''')
if __name__=='__main__':unittest.main()
