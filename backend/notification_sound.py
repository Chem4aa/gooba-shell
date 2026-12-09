"""A short, clear locally generated notification chime at PipeWire's native 48 kHz."""
import math
import struct
import wave


def create_chime(path):
    if path.exists():
        return path
    path.parent.mkdir(parents=True, exist_ok=True)
    rate = 48000
    lead = 0.025  # brief ultra-quiet lead-in to wake idle audio sinks before the attack
    duration = 0.28
    with wave.open(str(path), 'wb') as sound:
        sound.setnchannels(1)
        sound.setsampwidth(2)
        sound.setframerate(rate)
        samples = []
        total = int(rate * duration)
        lead_samples = int(rate * lead)
        for index in range(total):
            if index < lead_samples:
                # Near-silent wake pulse so PipeWire/ALSA opens the stream before the chime starts
                value = 0.0005 * math.sin(2 * math.pi * 440 * (index / rate))
            else:
                t = (index - lead_samples) / rate
                rem = (duration - lead) - t
                env = min(1.0, t / 0.010) * math.exp(-t * 14.0) * min(1.0, max(0.0, rem) / 0.035)
                # Warm two-harmonic bell chime (880 Hz + soft 1320 Hz fifth)
                tone = math.sin(2 * math.pi * 880 * t) + 0.34 * math.sin(2 * math.pi * 1320 * t)
                value = 0.42 * env * tone
            samples.append(struct.pack('<h', max(-32767, min(32767, int(32767 * value)))))
        sound.writeframes(b''.join(samples))
    return path
