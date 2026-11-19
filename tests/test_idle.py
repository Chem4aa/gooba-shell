from pathlib import Path
import os,sys,subprocess,tempfile,unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from core import Config
from idle import idle_command
ROOT=Path(__file__).resolve().parents[1]

class IdleTests(unittest.TestCase):
    def test_zero_starts_no_daemon(self):
        self.assertEqual(idle_command({'lockMinutes':0,'offMinutes':0,'suspendMinutes':0},ROOT),[])
    def test_zero_lock_disables_before_sleep_but_retains_other_timers(self):
        command=idle_command({'lockMinutes':0,'offMinutes':5,'suspendMinutes':10},ROOT)
        self.assertNotIn('before-sleep',command)
        self.assertFalse(any('isle-lock' in arg for arg in command))
        self.assertIn('systemctl suspend',command)
    def test_enabled_lock_guards_both_callbacks(self):
        command=idle_command({'lockMinutes':10,'offMinutes':0,'suspendMinutes':0},ROOT)
        self.assertIn('before-sleep',command)
        self.assertEqual(sum('--automatic' in arg for arg in command),2)
    def test_stale_automatic_callback_rechecks_saved_zero(self):
        with tempfile.TemporaryDirectory() as d:
            config=Config(Path(d)/'gooba-shell/settings.json');config.change('session.lockMinutes',0)
            # No lock binary/runtime/socket exists: a disabled callback must exit
            # before touching any of them.
            env=dict(os.environ,XDG_CONFIG_HOME=d,PATH='/missing')
            env.pop('XDG_RUNTIME_DIR',None)
            result=subprocess.run([sys.executable,str(ROOT/'bin/isle-lock'),'--automatic'],env=env,capture_output=True,text=True)
            self.assertEqual(result.returncode,0,result.stderr)

class IdleUpdateTests(unittest.IsolatedAsyncioTestCase):
    async def test_setting_change_applies_policy_immediately(self):
        import asyncio
        from unittest.mock import AsyncMock,Mock
        from service import Service
        with tempfile.TemporaryDirectory() as d:
            service=Service.__new__(Service)
            service.config=Config(Path(d)/'settings.json');service.lock=asyncio.Lock()
            service.send_config=Mock();service.idle_setup=AsyncMock();service.wake=Mock()
            await service.command({'op':'set','key':'session.lockMinutes','value':0})
            service.idle_setup.assert_awaited_once()
            self.assertEqual(service.config.data['session']['lockMinutes'],0)
