import importlib.util,json,shutil,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('benchmark_replay',ROOT/'tools/benchmark_replay.py');bench=importlib.util.module_from_spec(spec);spec.loader.exec_module(bench)
class BenchmarkTests(unittest.TestCase):
 def test_metrics_do_not_turn_missing_gpu_readings_into_zero(self):
  self.assertIsNone(bench.summarize([None,None]))
  self.assertEqual(bench.summarize([1,2,3,4])['mean'],2.5)
  self.assertEqual(bench.summarize([1,2,3,4])['p95'],4)
  sample=bench.summary([{'gpu':{'card0':{'gpuPercent':None}},'process':{}}])
  self.assertIsNone(sample['gpu']['card0']['gpuPercent'])
 def test_proc_sampling_is_real(self):
  import os
  data=bench.process_stats(os.getpid());self.assertGreater(data['rssMiB'],0);self.assertGreaterEqual(data['cpuSeconds'],0)
 def test_full_decode_validator_with_real_generated_media(self):
  if not shutil.which('ffmpeg') or not shutil.which('ffprobe'):self.skipTest('ffmpeg required')
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'test.mp4'
   proc=subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=128x72:rate=30','-f','lavfi','-i','sine=frequency=440:sample_rate=48000','-t','2','-c:v','libx264','-threads','1','-c:a','aac',str(path)],capture_output=True,text=True,timeout=20)
   self.assertEqual(proc.returncode,0,proc.stderr)
   result=bench.validate_clip(path,2);self.assertTrue(result['fullDecodePassed']);self.assertTrue(result['audio']);self.assertEqual(result['video']['width'],128)
   path.write_bytes(b'bad file')
   with self.assertRaises(RuntimeError):bench.validate_clip(path,2)
