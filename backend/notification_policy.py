"""Game visibility, independent of the performance preset and fullscreen state."""
import re

def game_visible(monitors,clients):
    visible={(m.get('id'),w.get('id')) for m in monitors for w in [m.get('activeWorkspace',{}),m.get('specialWorkspace',{})] if w.get('id') not in (None,0)}
    for c in clients:
        if c.get('hidden') or c.get('mapped') is False:continue
        if (c.get('monitor'),c.get('workspace',{}).get('id')) not in visible:continue
        tags={t.rstrip('*') for t in c.get('tags',[])}
        classes=[c.get('class',''),c.get('initialClass','')]
        if 'game' in tags or any(re.fullmatch(r'(steam_app_(?:[0-9]+|default)|gamescope)',s,re.I) for s in classes):return True
    return False
