"""Five real output-spectrum bands from CAVA; one capture shared by all bars."""
import asyncio
import shutil

CAVA_CONFIG = '''[general]
framerate = 20
bars = 5
[input]
method = pipewire
source = auto
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
channels = mono
bar_delimiter = 59
frame_delimiter = 10
'''

def parse_frame(line):
    try:
        values=[int(v) for v in line.decode().strip().split(';') if v]
        if len(values)!=5:return None
        return [max(0,min(100,v))/100 for v in values]
    except (ValueError,UnicodeError):return None

async def audio_loop(config, runtime, emit):
    path=runtime/'cava.conf';path.write_text(CAVA_CONFIG)
    while True:
        proc=None
        try:
            if config.data.get('gaming',{}).get('enabled',False) or not shutil.which('cava') or not config.data['bar']['audioVisualizer'] or 'media' not in config.data['bar']['modules']:
                await asyncio.sleep(1);continue
            proc=await asyncio.create_subprocess_exec('cava','-p',str(path),stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.DEVNULL)
            last=None
            while not config.data.get('gaming',{}).get('enabled',False) and config.data['bar']['audioVisualizer'] and 'media' in config.data['bar']['modules']:
                try:line=await asyncio.wait_for(proc.stdout.readline(),1)
                except asyncio.TimeoutError:continue
                if not line:break
                values=parse_frame(line)
                if values is not None and values!=last:
                    emit({'audioLevels':values});last=values
        except OSError:
            pass
        finally:
            if proc and proc.returncode is None:
                proc.terminate()
                try:await asyncio.wait_for(proc.wait(),2)
                except asyncio.TimeoutError:proc.kill();await proc.wait()
            emit({'audioLevels':[0]*5})
        await asyncio.sleep(2)
