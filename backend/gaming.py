"""Reversible compositor effects; no CPU/GPU clock or game process changes."""
import json
from core import atomic_json

class GameEffects:
    options=('decoration.blur.enabled','decoration.shadow.enabled','animations.enabled')
    def __init__(self,path):
        self.path=path;self.applied=False;self.original={}
        if path.exists():
            try:self.original=json.loads(path.read_text())
            except (ValueError,OSError):pass
    def reloaded(self):
        # A compositor reload has restored its own configured values.
        self.original={};self.applied=False;self.path.unlink(missing_ok=True)
    async def apply(self,enabled,run):
        if enabled and self.applied:return
        if not enabled and not self.original:return
        if enabled and not self.original:
            values={}
            for key in self.options:
                out,err=await run('hyprctl','-j','getoption',key)
                if err:raise ValueError('Game mode: could not read compositor effects: '+err)
                obj=json.loads(out);value=obj.get('int',obj.get('bool'))
                if value not in (0,1,False,True):raise ValueError('Unexpected compositor option: '+key)
                values[key]=bool(value)
            self.original=values;atomic_json(self.path,values)
        values={key:False for key in self.options} if enabled else self.original
        nested={}
        for key,value in values.items():
            branch=nested
            parts=key.split('.')
            for part in parts[:-1]:branch=branch.setdefault(part,{})
            branch[parts[-1]]=value
        def lua(value):
            if isinstance(value,dict):return '{'+','.join(k+'='+lua(v) for k,v in value.items())+'}'
            return 'true' if value else 'false'
        code='hl.config('+lua(nested)+')'
        _,err=await run('hyprctl','eval',code)
        if err:raise ValueError('Game mode could not update effects: '+err)
        self.applied=enabled
        if not enabled:self.original={};self.path.unlink(missing_ok=True)
