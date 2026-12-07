#!/usr/bin/env python3
"""Opt-in real GPU replay benchmark. Captures the selected screen and system audio."""
import argparse,asyncio,json,math,os,shutil,statistics,subprocess,sys,tempfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from replay import Replay,PROFILES
from telemetry import gpu_stats

def summarize(values):
 values=sorted(v for v in values if isinstance(v,(int,float)))
 return {'count':len(values),'mean':round(statistics.mean(values),3),'p95':round(values[max(0,math.ceil(len(values)*.95)-1)],3),'max':round(max(values),3)} if values else None

def process_stats(pid):
 try:
  base=Path('/proc')/str(pid);fields=(base/'stat').read_text().rsplit(')',1)[1].split()
  io={k:int(v) for k,v in (line.split(':') for line in (base/'io').read_text().splitlines())}
  return {'cpuSeconds':(int(fields[11])+int(fields[12]))/os.sysconf('SC_CLK_TCK'),'rssMiB':int(fields[21])*os.sysconf('SC_PAGE_SIZE')/1024**2,'writeBytes':io.get('write_bytes',0)}
 except (OSError,ValueError,IndexError):return {}

def gpu_sample():
 # The same lightweight sampler is used for baseline and replay phases.
 rows={r['id']:{'gpuPercent':r['usage'],'vramMiB':r['vramUsed']/1024**2 if r['vramUsed'] is not None else None,'encoderPercent':None} for r in gpu_stats()}
 if shutil.which('nvidia-smi'):
  try:
   p=subprocess.run(['nvidia-smi','--query-gpu=uuid,utilization.gpu,utilization.encoder,memory.used,power.draw','--format=csv,noheader,nounits'],capture_output=True,text=True,timeout=2)
   if p.returncode==0:
    for line in p.stdout.splitlines():
     ident,*values=[v.strip() for v in line.split(',')]
     def num(v):
      try:return float(v)
      except ValueError:return None
     if len(values)==4:rows[ident]=dict(zip(('gpuPercent','encoderPercent','vramMiB','powerWatts'),map(num,values)))
  except (OSError,subprocess.TimeoutExpired):pass
 return rows

async def sample_for(seconds,replay=None):
 samples=[];previous=None;deadline=time.monotonic()+seconds
 while time.monotonic()<deadline:
  now=time.monotonic();proc=process_stats(replay.process.pid) if replay and replay.process else {}
  row={'time':now,'gpu':await asyncio.to_thread(gpu_sample),'process':proc}
  if previous and proc and previous['process']:
   proc['cpuPercentOneCore']=100*(proc['cpuSeconds']-previous['process']['cpuSeconds'])/(now-previous['time'])
  samples.append(row);previous=row
  if replay and not replay.status()['active']:raise RuntimeError('Recorder exited during benchmark: '+replay.error)
  await asyncio.sleep(max(0,min(1,deadline-time.monotonic())))
 return samples

def summary(rows):
 devices={key for row in rows for key in row['gpu']}
 return {'gpu':{key:{metric:summarize([row['gpu'].get(key,{}).get(metric) for row in rows]) for metric in ('gpuPercent','encoderPercent','vramMiB','powerWatts')} for key in devices},'process':{metric:summarize([row['process'].get(metric) for row in rows]) for metric in ('cpuPercentOneCore','rssMiB','writeBytes')}}

def validate_clip(path,expected):
 probe=subprocess.run(['ffprobe','-v','error','-show_format','-show_streams','-of','json',str(path)],capture_output=True,text=True,timeout=30)
 if probe.returncode:raise RuntimeError('ffprobe rejected clip: '+probe.stderr[-1000:])
 data=json.loads(probe.stdout);video=next((s for s in data['streams'] if s['codec_type']=='video'),None)
 if not video:raise RuntimeError('Clip has no video stream')
 duration=float(data['format']['duration'])
 if not max(1,expected-5)<=duration<=expected+5:raise RuntimeError('Unexpected clip duration: '+str(duration))
 decode=subprocess.run(['ffmpeg','-v','error','-xerror','-i',str(path),'-map','0:v:0','-map','0:a?','-f','null','-'],capture_output=True,text=True,timeout=180)
 if decode.returncode:raise RuntimeError('Full clip decode failed: '+decode.stderr[-1000:])
 return {'path':str(path),'duration':duration,'bytes':path.stat().st_size,'video':{k:video.get(k) for k in ('codec_name','width','height','avg_frame_rate')},'audio':any(s['codec_type']=='audio' for s in data['streams']),'fullDecodePassed':True}

async def benchmark(args):
 report={'status':'not_validated','time':time.time(),'monitor':args.monitor,'workload':args.workload,'profiles':{},'limitations':['Overall GPU utilization includes the game, compositor and other clients. Encoder counters may be unavailable.','No automatic claim about game FPS or frame pacing; compare a repeatable game benchmark separately.']}
 try:
  missing=[n for n in ('gpu-screen-recorder','ffprobe','ffmpeg') if not shutil.which(n)]
  if missing:raise RuntimeError('Missing tools: '+', '.join(missing))
  if not Path('/dev/dri').exists() and not Path('/dev/nvidia0').exists():raise RuntimeError('GPU devices are not exposed in this environment; real capture and GPU performance cannot be validated.')
  if not (os.environ.get('WAYLAND_DISPLAY') or os.environ.get('DISPLAY')):raise RuntimeError('Run this from the live graphical session')
  info=subprocess.run(['gpu-screen-recorder','--version'],capture_output=True,text=True,timeout=10);report['recorderVersion']=(info.stdout+info.stderr).strip()
  with tempfile.TemporaryDirectory(prefix='gooba-replay-benchmark-') as runtime:
   replay=Replay(args.output/'clips',Path(runtime),lambda event:None)
   try:
    for profile in args.profiles:
     print('Baseline before '+profile,flush=True);baseline=await sample_for(args.baseline)
     print('Capturing '+profile+'; keep the workload unchanged',flush=True)
     await replay.start(args.monitor,30,profile,args.audio)
     await asyncio.sleep(5)
     samples=await sample_for(args.seconds,replay);clips=[];latencies=[]
     for _ in range(3):
      start=time.monotonic();replay.save();await replay.save_task;latencies.append(time.monotonic()-start)
      if replay.error or not replay.last:raise RuntimeError(replay.error or 'No saved clip returned')
      clips.append(Path(replay.last));await asyncio.sleep(2)
     await replay.stop()
     validations=[await asyncio.to_thread(validate_clip,path,30) for path in clips]
     if len(set(clips))!=3:raise RuntimeError('Repeated saves overwrote a clip')
     if args.audio and not all(v['audio'] for v in validations):raise RuntimeError('A clip is missing its requested audio stream')
     before=summary(baseline);during=summary(samples)
     delta={}
     for key,metrics in during['gpu'].items():
      a=before['gpu'].get(key,{}).get('gpuPercent');b=metrics.get('gpuPercent')
      delta[key]=round(b['mean']-a['mean'],3) if a and b else None
     report['profiles'][profile]={'baseline':before,'replay':during,'gpuMeanDeltaPercentagePoints':delta,'saveLatencySeconds':summarize(latencies),'clips':validations,'samples':samples,'baselineSamples':baseline}
   finally:await replay.stop()
  report['status']='capture_validated_performance_requires_review'
 except Exception as error:report['error']=str(error)
 args.output.mkdir(parents=True,exist_ok=True);path=args.output/'report.json';path.write_text(json.dumps(report,indent=2)+'\n');print(str(path),flush=True)
 return report
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--monitor',required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--seconds',type=int,default=120);p.add_argument('--baseline',type=int,default=30);p.add_argument('--profiles',nargs='+',choices=list(PROFILES),default=list(PROFILES));p.add_argument('--audio',action='store_true');p.add_argument('--workload',default='unspecified');a=p.parse_args()
 if a.seconds<30 or a.baseline<10:p.error('Use at least 30 capture seconds and 10 baseline seconds')
 if len(a.profiles)!=len(set(a.profiles)):p.error('Profiles must be unique')
 result=asyncio.run(benchmark(a));sys.exit(0 if result['status']=='capture_validated_performance_requires_review' else 1)
