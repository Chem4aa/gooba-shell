"""Read GPU activity without launching a monitoring process or requiring root."""
from pathlib import Path
import re


def gpu_stats(drm_root=Path('/sys/class/drm')):
    rows = []
    for card in sorted(Path(drm_root).glob('card*')):
        if not re.fullmatch(r'card\d+', card.name):
            continue
        device = card / 'device'
        try:
            vendor = (device / 'vendor').read_text().strip()
        except OSError:
            continue
        usage = None
        try:
            value = int((device / 'gpu_busy_percent').read_text())
            if 0 <= value <= 100:
                usage = value
        except (OSError, ValueError):
            pass
        try:
            vram = int((device / 'mem_info_vram_total').read_text())
        except (OSError, ValueError):
            vram = 0
        brand = {'0x1002': 'AMD', '0x10de': 'NVIDIA', '0x8086': 'Intel'}.get(vendor, 'GPU')
        def metric(path,scale=1):
            try:return round(int(path.read_text())/scale,1)
            except (OSError,ValueError):return None
        used=metric(device/'mem_info_vram_used')
        sensor=next(iter(sorted(device.glob('hwmon/hwmon*/temp1_input'))),None)
        temperature=metric(sensor,1000) if sensor else None
        rows.append({'vramUsed':used,'temperature':temperature,'id': card.name, 'name': f'{brand} GPU · {card.name}',
                     'usage': usage, 'vramTotal': vram})
    return sorted(rows, key=lambda row: row['vramTotal'], reverse=True)


class UsageMonitor:
    """On-demand, bounded history; no monitoring subprocess or privileged reads."""
    def __init__(self,proc=Path('/proc'),drm=Path('/sys/class/drm'),clock=None):
        import time
        self.proc=Path(proc);self.drm=Path(drm);self.clock=clock or time.time
        self.previous={};self.history=[];self.last=None

    def sample(self):
        now=self.clock()
        if self.last and now-self.last['time']<.5:return self.last
        if self.last and now-self.last['time']>3:self.previous={}
        cpus={};values={}
        try:
            for line in (self.proc/'stat').read_text().splitlines():
                name,*fields=line.split()
                if not re.fullmatch(r'cpu\d*',name):continue
                nums=list(map(int,fields[:8]));total=sum(nums);idle=sum(nums[3:5]);cpus[name]=(total,idle)
                old=self.previous.get(name)
                values[name]=round(max(0,min(100,100*(1-(idle-old[1])/(total-old[0])))),1) if old and total>old[0] else None
        except (OSError,ValueError):pass
        self.previous=cpus
        mem={}
        try:mem={k:int(v.split()[0])*1024 for k,v in (line.split(':',1) for line in (self.proc/'meminfo').read_text().splitlines())}
        except (OSError,ValueError):pass
        total=mem.get('MemTotal',0);available=mem.get('MemAvailable');used=max(0,total-available) if total and available is not None else None
        swap=mem.get('SwapTotal',0);swap_used=max(0,swap-mem.get('SwapFree',swap))
        gpus=gpu_stats(self.drm)
        row={'time':now,'cpu':values.get('cpu'),'memory':round(100*used/total,1) if used is not None else None,
             'gpus':{g['id']:g['usage'] for g in gpus}}
        self.history=[r for r in self.history if now-120<=r['time']<=now][-119:]+[row]
        self.last=dict(row,cores=[{'name':n,'usage':v} for n,v in values.items() if n!='cpu'],
                       memoryTotal=total,memoryUsed=used,memoryAvailable=available,swapTotal=swap,swapUsed=swap_used,
                       gpuDetails=gpus,history=list(self.history))
        return self.last
