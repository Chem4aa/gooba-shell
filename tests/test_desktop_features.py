import asyncio
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import AsyncMock, Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'backend'))
from core import Config
from service import Service
from telemetry import gpu_stats


class GpuTelemetryTests(unittest.TestCase):
    def test_devices_missing_metrics_and_invalid_values(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name, busy, memory in [('card0', '0', '512'), ('card1', '47', '16384'), ('card2', 'not available', '0'), ('card3', '180', '0')]:
                device = root / name / 'device'
                device.mkdir(parents=True)
                (device / 'vendor').write_text('0x1002')
                (device / 'gpu_busy_percent').write_text(busy)
                (device / 'mem_info_vram_total').write_text(memory)
            rows = gpu_stats(root)
            self.assertEqual(rows[0]['id'], 'card1')
            self.assertEqual(rows[0]['usage'], 47)
            self.assertEqual(rows[1]['usage'], 0)
            self.assertIsNone(rows[2]['usage'])
            self.assertIsNone(rows[3]['usage'])
            (root / 'card1/device/gpu_busy_percent').unlink()
            self.assertIsNone(gpu_stats(root)[0]['usage'])


class MonitorWallpaperTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.s = Service.__new__(Service)
        self.s.lock = asyncio.Lock()
        self.s.wake = asyncio.Event()
        self.s.config = Config(Path(self.temp.name) / 'settings.json')
        self.s.monitors = [{'name': 'DP-1'}, {'name': 'HDMI-A-1'}]
        self.s.wp = Mock(poster=AsyncMock(return_value='/tmp/poster.png'))
        self.s.send_config = Mock()

    async def test_apply_all_once_and_preserve_disconnected_output(self):
        self.s.config.change('wallpaper.outputs', {'DP-9': {'path': '/tmp/old.png'}})
        await self.s.command({'op': 'wallpaper', 'monitor': '*', 'value': '/tmp/new.mp4'})
        outputs = self.s.config.data['wallpaper']['outputs']
        self.assertEqual(outputs['DP-1'], outputs['HDMI-A-1'])
        self.assertEqual(outputs['DP-9']['path'], '/tmp/old.png')
        self.assertNotIn('*', outputs)
        self.s.wp.poster.assert_awaited_once()
        self.assertEqual(Config(self.s.config.path).data['wallpaper']['outputs'], outputs)
        await self.s.command({'op': 'wallpaper-remove', 'value': '*'})
        self.assertEqual(list(self.s.config.data['wallpaper']['outputs']), ['DP-9'])

    async def test_failed_poster_does_not_change_assignments(self):
        self.s.wp.poster.side_effect = ValueError('Unreadable wallpaper')
        with self.assertRaises(ValueError):
            await self.s.command({'op': 'wallpaper', 'monitor': '*', 'value': '/tmp/broken.mp4'})
        self.assertEqual(self.s.config.data['wallpaper']['outputs'], {})

    async def test_single_monitor_and_no_connected_monitors(self):
        await self.s.command({'op': 'wallpaper', 'monitor': 'DP-1', 'value': '/tmp/one.png'})
        self.assertEqual(list(self.s.config.data['wallpaper']['outputs']), ['DP-1'])
        self.s.monitors = []
        with self.assertRaisesRegex(ValueError, 'No connected monitors'):
            await self.s.command({'op': 'wallpaper', 'monitor': '*', 'value': '/tmp/all.png'})
