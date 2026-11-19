"""Render Fastfetch's familiar information card in the current shell palette."""
import json,shlex
from pathlib import Path

def fastfetch_config(config,palette):
    root=Path(__file__).resolve().parents[1]
    data=json.loads((root/'config/fastfetch.json').read_text())
    def ansi(color):
        return '\x1b[38;2;'+ ';'.join(str(int(color[i:i+2],16)) for i in (1,3,5))+'m'
    data['logo']={'type':'command-raw','source':shlex.quote(str(config/'app/bin/isle-fastfetch-logo')),
                  'color':{'1':palette['accent']},'padding':{'top':1,'left':1,'right':4}}
    data['display']['color']={'keys':palette['accent'],'output':palette['text'],'separator':palette['muted']}
    data['display']['constants']=[ansi(palette['text']),ansi(palette['accent']),ansi(palette['muted']),ansi(palette['accent'])]
    return json.dumps(data,indent=2)+'\n'
