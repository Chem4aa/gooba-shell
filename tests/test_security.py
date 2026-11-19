import asyncio,json,os,shutil,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
import security_scan as scan
from security_manager import Security
from tests import test_profile_editor
class Checks(unittest.TestCase):
 def test_missing_data_is_not_safe_and_permissions_are_read_only(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);home=root/'home';home.mkdir();ssh=home/'.ssh';ssh.mkdir();key=ssh/'id_ed25519';key.write_text('fixture');key.chmod(0o644)
   r=scan.Report('local')
   with patch.object(scan.shutil,'which',return_value=None):scan.local_checks(r,home,root/'proc',root/'sys')
   self.assertTrue(any(f['severity']=='unknown' for f in r.data['findings']))
   self.assertTrue(any(f['severity']=='review' and str(key) in f['evidence'] for f in r.data['findings']))
   self.assertEqual(key.stat().st_mode&0o777,0o644);self.assertEqual(key.read_text(),'fixture')
 def test_detections_and_limits_are_distinct(self):
  r=scan.Report('files');scan.parse_clam(r,1,'/tmp/clean: Heuristics.Limits.Exceeded.MaxFileSize FOUND\n/tmp/test: Eicar-Signature FOUND\n')
  self.assertEqual([f['severity'] for f in r.data['findings'][:2]],['incomplete','detection'])
  r=scan.Report('files');scan.parse_clam(r,2,'Database ERROR');self.assertTrue(any(f['severity']=='incomplete' for f in r.data['findings']))
 def test_path_and_command_safety(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'--remove; test';p.write_text('x');args=scan.clam_command(str(p));self.assertEqual(args[-2:],['--',str(p)])
   self.assertNotIn('--remove',args);self.assertIn('--follow-dir-symlinks=0',args)
  with self.assertRaises(ValueError):scan.clam_command('/proc')
  with self.assertRaises(ValueError):scan.clam_command('/')
 def test_output_and_timeout_bounds(self):
  with self.assertRaises(ValueError):scan.command([sys.executable,'-c','print("x"*600000)'])
  with self.assertRaises(ValueError):scan.command([sys.executable,'-c','import time;time.sleep(3)'],.03)
 def test_package_errors_are_not_advisory_findings(self):
  with patch.object(scan.shutil,'which',return_value='/usr/bin/arch-audit'),patch.object(scan,'command',return_value=(1,'connection failed')):
   r=scan.Report('packages');scan.packages(r);self.assertEqual(r.data['findings'][0]['severity'],'unknown')
  with patch.object(scan.shutil,'which',return_value='/usr/bin/arch-audit'),patch.object(scan,'command',return_value=(0,'fixture\thigh\tCVE-2026-1234\t2.0\n')):
   r=scan.Report('packages');scan.packages(r);self.assertEqual(r.data['findings'][0]['severity'],'review')
 def test_gui_opens_without_starting_scan(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot{
 property var sent:[]
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:850;Settings{anchors.fill:parent}}
 Component.onCompleted:{Store.transport=m=>sent.push(m);Store.section="Security";Store.security={running:false,status:"Test report",report:{finished:1,duration:.1,peakProcessMiB:12,coverage:["Fixture only"],omitted:0,findings:[{severity:"review",title:"Permissions",evidence:"<b>plain text</b>",advice:"Review"}]}};}
 Timer{interval:500;running:true;onTriggered:{if(sent.some(m=>m.op==="security-start"))console.error("AUTOSCAN_FAILED");Qt.quit();}}
}''')
class Lifecycle(unittest.IsolatedAsyncioTestCase):
 async def test_idle_cancel_and_busy_guard(self):
  with tempfile.TemporaryDirectory() as d:
   events=[];s=Security(Path(d),events.append);self.assertIsNone(s.task);s.publish();self.assertFalse(events[-1]['security']['running'])
   s.start('local')
   with self.assertRaises(ValueError):s.start('local')
   await s.cancel();self.assertFalse(s.state['running']);self.assertIsNone(s.proc)
 async def test_real_local_worker_and_private_report(self):
  with tempfile.TemporaryDirectory() as d:
   s=Security(Path(d),lambda _:None);s.start('local');await asyncio.wait_for(s.task,10)
   self.assertFalse(s.state['running']);self.assertIsNotNone(s.state['report'])
   p=Path(d)/'security/latest.json';self.assertEqual(p.stat().st_mode&0o777,0o600)

 async def test_cancel_terminates_running_worker(self):
  with tempfile.TemporaryDirectory() as d:
   original=asyncio.create_subprocess_exec
   async def sleeper(*args,**kwargs):return await original(sys.executable,'-c','import time;time.sleep(60)',**kwargs)
   s=Security(Path(d),lambda _:None)
   with patch('security_manager.asyncio.create_subprocess_exec',side_effect=sleeper):
    s.start('local')
    for _ in range(100):
     if s.proc:break
     await asyncio.sleep(.01)
    proc=s.proc;self.assertIsNotNone(proc);await s.cancel();self.assertIsNotNone(proc.returncode);self.assertFalse(s.state['running'])
