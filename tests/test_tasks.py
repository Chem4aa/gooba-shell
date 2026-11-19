from pathlib import Path
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from tasks import TaskMonitor,read_process
from notification_sound import create_chime

class TaskTests(unittest.TestCase):
    def test_sample_contains_live_processes_and_protects_shell(self):
        monitor=TaskMonitor();rows=monitor.sample()
        row=next(r for r in rows if r['pid']==os.getpid())
        self.assertFalse(row['canEnd']);self.assertGreater(row['memory'],0)
        self.assertIsNone(row['cpu'])
        row=next(r for r in monitor.sample() if r['pid']==os.getpid())
        self.assertGreaterEqual(row['cpu'],0)

    def test_terminate_only_matching_confirmed_identity(self):
        monitor=TaskMonitor()
        child=subprocess.Popen(['sleep','30'])
        try:
            row=read_process(Path('/proc')/str(child.pid))
            with self.assertRaisesRegex(ValueError,'Process changed'):
                monitor.terminate(child.pid,'wrong-start-time')
            self.assertIsNone(child.poll())
            monitor.terminate(child.pid,row['start'])
            self.assertEqual(child.wait(timeout=5),-15)
        finally:
            if child.poll() is None:child.kill();child.wait()
        with self.assertRaisesRegex(ValueError,'protected'):
            monitor.terminate(os.getpid(),'unused')

    def test_chime_is_short_and_cached(self):
        import wave
        with tempfile.TemporaryDirectory() as folder:
            path=create_chime(Path(folder)/'chime.wav');mtime=path.stat().st_mtime_ns
            with wave.open(str(path)) as wav:
                self.assertLess(wav.getnframes()/wav.getframerate(),.3)
                self.assertEqual(wav.getnchannels(),1)
            create_chime(path);self.assertEqual(path.stat().st_mtime_ns,mtime)
