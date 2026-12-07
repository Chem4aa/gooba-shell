"""Threshold-based resource usage alerts with cooldown and hysteresis."""
import time


class UsageAlerts:
    def __init__(self, clock=None):
        self.clock = clock or time.monotonic
        self.last_sent = {}
        self.serial = 0

    def check(self, prefs, state):
        if not prefs or not prefs.get('usageAlerts', False):
            self.last_sent.clear()
            return []
        now = self.clock()
        cooldown = max(60.0, float(prefs.get('alertCooldown', 5)) * 60.0)
        gpu_max = None
        gpu_label = 'GPU'
        for gpu in state.get('gpus') or []:
            val = gpu.get('usage')
            if isinstance(val, (int, float)) and (gpu_max is None or val > gpu_max):
                gpu_max = val
                gpu_label = gpu.get('name') or 'GPU'
        metrics = [
            ('cpu', 'CPU', state.get('cpu'), prefs.get('cpuThreshold', 90), 'cpu'),
            ('memory', 'RAM', state.get('memory'), prefs.get('memoryThreshold', 90), 'memory'),
            ('gpu', gpu_label, gpu_max, prefs.get('gpuThreshold', 95), 'video-display'),
            ('disk', 'Disk', state.get('disk'), prefs.get('diskThreshold', 90), 'drive-harddisk'),
        ]
        alerts = []
        for key, label, value, limit, icon in metrics:
            if value is None or not isinstance(value, (int, float)):
                continue
            limit = float(limit)
            if value <= limit - 5.0:
                self.last_sent.pop(key, None)
                continue
            if value >= limit:
                prev = self.last_sent.get(key)
                if prev is None or now - prev >= cooldown:
                    self.last_sent[key] = now
                    self.serial += 1
                    pct = round(value)
                    lim = round(limit)
                    alerts.append({
                        'id': -500000 - self.serial,
                        'app': 'Gooba Shell',
                        'summary': f'High {label} usage ({pct}%)',
                        'body': f'{label} usage reached {pct}% (limit: {lim}%).',
                        'icon': icon,
                        'resource': key,
                        'value': pct,
                        'threshold': lim,
                    })
        return alerts
