"""A short, quiet locally generated notification chime."""
import math
import struct
import wave


def create_chime(path):
    if path.exists():return path
    path.parent.mkdir(parents=True,exist_ok=True)
    rate=24000;duration=.22
    with wave.open(str(path),'wb') as sound:
        sound.setnchannels(1);sound.setsampwidth(2);sound.setframerate(rate)
        samples=[]
        for index in range(int(rate*duration)):
            t=index/rate
            envelope=min(1,t/.015)*math.exp(-t*20)*min(1,(duration-t)/.03)
            value=.22*envelope*(math.sin(2*math.pi*880*t)+.3*math.sin(2*math.pi*1320*t))
            samples.append(struct.pack('<h',int(32767*value)))
        sound.writeframes(b''.join(samples))
    return path
