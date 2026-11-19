import json,sys,unittest
from pathlib import Path
from unittest.mock import AsyncMock
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from audio_devices import select_audio_device

def graph():
    return json.dumps([{'id':i,'type':'PipeWire:Interface:Node','info':{'props':{'media.class':kind,'object.serial':serial}}} for i,kind,serial in [(40,'Audio/Sink',900),(41,'Audio/Source',901),(60,'Stream/Output/Audio',960),(61,'Stream/Output/Audio',961),(62,'Stream/Input/Audio',962)]])

class RoutingTests(unittest.IsolatedAsyncioTestCase):
    async def test_moves_all_playback_using_serial_not_sink_id(self):
        run=AsyncMock(side_effect=[(graph(),''),('',''),('',''),('','')])
        await select_audio_device(40,run)
        self.assertEqual([c.args for c in run.await_args_list],[('pw-dump',),('wpctl','set-default','40'),('pw-metadata','-n','default','60','target.object','900','Spa:Id'),('pw-metadata','-n','default','61','target.object','900','Spa:Id')])
    async def test_input_does_not_move_playback_or_monitor_recorders(self):
        run=AsyncMock(side_effect=[(graph(),''),('','')])
        await select_audio_device(41,run)
        self.assertEqual(run.await_count,2)
    async def test_missing_device_does_not_change_default(self):
        run=AsyncMock(return_value=(graph(),''))
        with self.assertRaisesRegex(ValueError,'no longer available'):await select_audio_device(999,run)
        self.assertEqual(run.await_count,1)
    async def test_failed_default_does_not_move_streams(self):
        run=AsyncMock(side_effect=[(graph(),''),('','disconnected')])
        with self.assertRaisesRegex(ValueError,'default audio'):await select_audio_device(40,run)
        self.assertEqual(run.await_count,2)
    async def test_move_errors_reported(self):
        run=AsyncMock(side_effect=[(graph(),''),('',''),('','denied'),('',''),(graph(),'')])
        with self.assertRaisesRegex(ValueError,'could not be moved'):await select_audio_device(40,run)
    async def test_closed_stream_not_an_error(self):
        run=AsyncMock(side_effect=[(graph(),''),('',''),('','gone'),('',''),('[]','')])
        await select_audio_device(40,run)
