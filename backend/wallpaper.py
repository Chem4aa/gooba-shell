"""Supervise persistent Gooba image/video renderers, one scene per monitor."""
import asyncio
import hashlib
import json
import os
import time
import sys
from pathlib import Path
from core import pause_reasons, ROOT

VIDEO={'.mp4','.mkv','.webm','.mov','.m4v','.avi'}
async def run(*args, timeout=5):
    try:
        p=await asyncio.create_subprocess_exec(*map(str,args),stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE)
        try: out,err=await asyncio.wait_for(p.communicate(),timeout)
        except asyncio.CancelledError:
            if p.returncode is None: p.kill()
            await p.wait(); raise
        except asyncio.TimeoutError:
            p.kill(); await p.wait(); return '', 'Command timed out'
        return out.decode(errors='replace').strip(), (err.decode(errors='replace').strip() or out.decode(errors='replace').strip() or f'Command failed ({p.returncode})') if p.returncode else ''
    except OSError as e: return '',str(e)

class Wallpapers:
    def __init__(self,runtime,cache,emit):
        self.runtime=Path(runtime); self.cache=Path(cache); self.emit=emit; self.players={}; self.posters={}; self.failed={}
    async def poster(self,path):
        path=Path(path).expanduser().resolve()
        if not path.is_file(): raise ValueError(f'Wallpaper not found: {path}')
        if path.suffix.lower() not in VIDEO: return str(path)
        tag=hashlib.sha256(f'{path}:{path.stat().st_mtime_ns}'.encode()).hexdigest()[:16]
        dest=self.cache/f'{tag}.jpg'; dest.parent.mkdir(parents=True,exist_ok=True)
        if not dest.exists():
            _,err=await run('ffmpeg','-v','error','-i',path,'-frames:v','1','-vf','scale=512:-1','-y',dest,timeout=20)
            if err or not dest.exists(): raise ValueError('Could not extract wallpaper poster: '+err)
        return str(dest)
    def write_control(self,p):
        control=Path(p['control']); temporary=control.with_suffix('.tmp')
        temporary.write_text(json.dumps(p['request'])); temporary.replace(control)

    async def reports(self,p):
        """Drain logs continuously; acknowledgements describe presented generations."""
        async for raw in p['proc'].stdout:
            line=raw.decode(errors='replace')
            p['log'].write(raw); p['log'].flush()
            if 'GOOBA_WALLPAPER ' not in line: continue
            try: report=json.loads(line.split('GOOBA_WALLPAPER ',1)[1])
            except ValueError: continue
            if report.get('generation')!=p['request']['generation']: continue
            p['error']=report.get('error',''); p['fallback']=report.get('fallback','')
            p['ready']=not bool(p['error']) or p['ready']
            p['ack'].set()
            if p['error'] or p['fallback']: self.emit({'notice':p['error'] or p['fallback']})

    async def ready(self,name,timeout=12):
        p=self.players.get(name)
        if not p: return False
        try: await asyncio.wait_for(p['ack'].wait(),timeout)
        except asyncio.TimeoutError: return False
        return not bool(p['error']) and p['proc'].returncode is None

    async def stop(self,name):
        p=self.players.pop(name,None)
        if not p: return
        proc=p['proc']
        if proc.returncode is None:
            try: proc.terminate()
            except ProcessLookupError: pass
            try: await asyncio.wait_for(proc.wait(),2)
            except asyncio.TimeoutError: proc.kill(); await proc.wait()
        await p['reader']
        p['log'].close(); Path(p['control']).unlink(missing_ok=True)

    async def sync(self,config,monitors,clients,locked=False,on_battery=False,battery=100):
        policy=config['wallpaper']; outputs=policy['outputs']; live_names={m['name'] for m in monitors}
        self.runtime.mkdir(parents=True,exist_ok=True); self.cache.mkdir(parents=True,exist_ok=True)
        for name in list(self.players):
            if name not in live_names or name not in outputs: await self.stop(name)
        for m in monitors:
            name=m['name']; entry=outputs.get(name)
            if not entry: continue
            path=Path(entry['path']).expanduser().resolve(); video=path.suffix.lower() in VIDEO
            appearance=config.get('appearance',{})
            duration=0 if appearance.get('reducedMotion') else min(1800,max(0,int(appearance.get('animationMs',190)*({'efficient':1.5,'balanced':3,'quality':4}.get(policy['preset'],3)))))
            stamp=path.stat().st_mtime_ns if path.is_file() else 0
            signature=json.dumps([str(path),stamp,policy['hwdec'],policy['preset'],policy['fit'],duration])
            p=self.players.get(name)
            if p and (p['proc'].returncode is not None or p['hwdec']!=policy['hwdec']):
                dead=p['proc'].returncode is not None
                await self.stop(name); p=None
                if dead:
                    self.failed[name]=(signature,time.monotonic())
                    self.emit({'error':f'Gooba Wallpapers exited on {name}; showing preview. Check wallpaper log.'})
            failed=self.failed.get(name)
            if not p and failed and failed[0]==signature and time.monotonic()-failed[1]<30: continue
            reasons=pause_reasons(m,clients,policy,locked,on_battery,battery) if video else []
            if not p:
                tag=hashlib.sha256(name.encode()).hexdigest()[:12]
                control=str(self.runtime/('wallpaper-'+tag+'.json'))
                logpath=self.cache/('wallpaper-'+tag+'.log')
                if logpath.exists() and logpath.stat().st_size>1048576:logpath.replace(logpath.with_suffix('.previous.log'))
                log=logpath.open('ab')
                # Seed the control file before launching; subsequent writes are atomic.
                p={'control':control,'signature':'','hwdec':policy['hwdec'],'request':{},'ready':False,
                   'ack':asyncio.Event(),'error':'','fallback':'','frozen':bool(reasons),'resume_at':None,'reasons':reasons,'log':log}
                try:
                    poster=entry.get('poster') or await self.poster(path)
                    self.configure(p,path,poster,video,policy,duration,signature)
                    proc=await asyncio.create_subprocess_exec(sys.executable,str(ROOT/'bin/gooba-wallpapers'),'--supervised','--monitor',name,'--control',control,'--hwdec',policy['hwdec'],stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.STDOUT,start_new_session=True)
                    p['proc']=proc; self.players[name]=p; p['reader']=asyncio.create_task(self.reports(p))
                except (OSError,ValueError) as error:
                    log.close(); Path(control).unlink(missing_ok=True)
                    self.failed[name]=(signature,time.monotonic()); self.emit({'error':str(error)}); continue
            p['reasons']=reasons
            previous=p['frozen']
            if reasons: p['frozen']=True; p['resume_at']=None
            elif p['frozen']:
                if p['resume_at'] is None:p['resume_at']=time.monotonic()+policy['resumeDelay']
                if time.monotonic()>=p['resume_at']:p['frozen']=False;p['resume_at']=None
            if p['signature']!=signature:
                try:poster=entry.get('poster') or await self.poster(path)
                except (OSError,ValueError) as error:
                    self.emit({'error':str(error)});continue
                self.configure(p,path,poster,video,policy,duration,signature)
            elif previous!=p['frozen']:
                p['request']['paused']=p['frozen'];self.write_control(p)

    def configure(self,p,path,poster,video,policy,duration,signature):
        p['signature']=signature;p['ack'].clear();p['error']='';p['fallback']=''
        p['request']={'generation':p['request'].get('generation',0)+1,'url':path.as_uri(),
                      'poster':Path(poster).expanduser().resolve().as_uri(),'video':video,'fit':policy['fit'],
                      'preset':policy['preset'],'duration':duration,'paused':p['frozen']}
        self.write_control(p)

    def status(self):
        return {n:{'pid':p['proc'].pid,'frozen':p['frozen'],'reasons':p['reasons'],'ready':p['ready'] and p['proc'].returncode is None,
                   'backend':'gooba-wallpapers','fallback':p['fallback'],'error':p['error']} for n,p in self.players.items()}
    async def close(self):
        for n in list(self.players): await self.stop(n)
