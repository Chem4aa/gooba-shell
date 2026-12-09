"""Configuration, color extraction and fullscreen policy. No compositor required."""
from desktop_settings import LAYOUTS, validate_desktop, settings_catalog
from setting_help import HELP
import ast
import colorsys
import copy
import json
import math
import operator
import os
import re
import tempfile
import fcntl
from contextlib import contextmanager
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HOME_MODULES = ['user', 'date', 'system', 'media', 'controls']
BAR_MODULES = ['launcher', 'workspaces', 'media', 'clock', 'network', 'volume', 'battery', 'tray', 'session', 'settings']
DEFAULTS = {
 'version': 1,
 'updates': {'automatic': True},
 'gaming': {'enabled': False},
 'replay': {'seconds':'60','profile':'balanced','audio':True},
 'dock': {'enabled':False,'monitor':'','iconSize':40,'padding':10,'spacing':6,'autoHide':False,'hideDelay':650,'margin':12,'showRunning':True,'pins':['browser','fileExplorer','terminal','notepad']},
 'displays': {'main': ''},
 'weather': {'location':'','units':'celsius'},
 'workspaces': {'names':'communication,music,sysmon,todo,special'},
 'keyboard': {'primary':'us','secondary':'latam','primaryVariant':'','secondaryVariant':'','switchShortcut':'alt-shift','repeatRate':35,'repeatDelay':250,'numlock':False},
 'pointer': {'sensitivity':-.5,'acceleration':'flat','naturalScroll':False,'scrollSpeed':1.0,'leftHanded':False,'touchpadNatural':True,'tapToClick':True,'disableWhileTyping':True,'touchpadScroll':.3},
 'windows': {'innerGap':5,'outerGap':10,'singleGap':20,'workspaceGap':20,'borderSize':1,'rounding':15},
 'applications': {'browser':'helium','fileExplorer':'gooba-files','terminal':'kitty.desktop','notepad':'gooba-notepad'},
 'island': {'edge': 'top', 'align': 'center', 'offset': 0, 'margin': 14, 'width': 760,
            'thickness': 48, 'dashboardWidth': 820, 'dashboardHeight': 490, 'monitor': '',
            'spaceMode': 'overlay', 'monitorMode': 'single', 'notch': False, 'autoHide': False, 'hideFullscreen': True},
 'appearance': {'theme': 'slime', 'source': 'wallpaper', 'accent': '#b9a0f7', 'mode': 'dark', 'opacity': .9, 'glassEffect': True,
                'mainIcon':'isle',
                'iconTheme':'Adwaita', 'cursorTheme':'', 'cursorSize':24,
                'radius': 24, 'cardRadius': 16, 'font': 'Inter', 'fontSize': 13,
                'animationMs': 190, 'windowAnimationSpeed': 3.5, 'reducedMotion': False, 'border': True},
 'dashboard': {'modules': HOME_MODULES, 'sizes': {'user': 2, 'date': 1, 'system': 1, 'media': 3, 'controls': 1},
               'rail': ['home', 'tasks', 'wallpaper', 'settings', 'notifications', 'session']},
 'bar': {'widthMode': 'fixed', 'modules': [m for m in BAR_MODULES if m != 'settings'], 'workspaceCount': 5, 'clock24': True, 'showMediaTitle': True, 'scrollMediaTitle': True, 'audioVisualizer': True, 'maxTrayIcons': 3},
 'wallpaper': {'folder': '~/Videos/wallpapers', 'outputs': {}, 'paletteMonitor': '', 'pauseFullscreen': True, 'pauseCovered': False,
               'pauseBattery': False, 'lowBattery': 20, 'hwdec': 'auto-safe', 'fit': 'crop',
               'preset': 'balanced', 'resumeDelay': 1.0},
 'search': {'apps': True, 'windows': True, 'actions': True, 'calculator': True, 'limit': 12},
 'notifications': {'dnd': False, 'timeout': 6, 'historyLimit': 60, 'monitorMode':'main', 'position': 'top-right', 'monitor': '', 'margin': 20, 'x': 100, 'y': 0, 'sound': True, 'soundVolume': .25,
                   'usageAlerts': False, 'cpuThreshold': 90, 'memoryThreshold': 90, 'gpuThreshold': 95, 'diskThreshold': 90, 'alertCooldown': 5},
 'session': {'lockMinutes': 10, 'offMinutes': 15, 'suspendMinutes': 0},
}
# Schema doubles as the UI control catalog. Every exposed control has a consumer.
SCHEMA = [
 ('Appearance','appearance.theme','Shell theme','choice',['slime','legacy']),
 ('Appearance','appearance.mainIcon','Main shell icon','text',[]),
 ('Appearance','appearance.iconTheme','Application icon theme','text',[]),
 ('Appearance','appearance.cursorTheme','Cursor theme','text',[]),
 ('Appearance','appearance.cursorSize','Cursor size','number',[16,64,1]),
 ('Displays','displays.main','Main monitor','text',[]),
 ('Notifications','notifications.monitorMode','Notification display','choice',['main','active']),
 ('Dock','dock.enabled','Show bottom app dock','bool',[]),
 ('Dock', 'dock.padding', 'Dock internal padding (px)', 'number', [2, 32, 1]),
 ('Dock', 'dock.spacing', 'Space between apps (px)', 'number', [0, 24, 1]),
 ('Dock', 'dock.autoHide', 'Automatically hide the dock', 'bool', []),
 ('Dock', 'dock.hideDelay', 'Hide delay (ms)', 'number', [100, 2500, 50]),
 ('Weather', 'weather.location', 'City and country', 'text', []),
 ('Weather', 'weather.units', 'Temperature unit', 'choice', ['celsius', 'fahrenheit']),

 ('Dock','dock.monitor','Dock monitor (blank = main)','text',[]),
 ('Dock','dock.iconSize','Dock icon size (px)','number',[28,64,2]),
 ('Dock','dock.margin','Dock bottom margin (px)','number',[0,64,1]),
 ('Dock','dock.showRunning','Show running apps','bool',[]),
 ('Special workspaces','workspaces.names','Workspace names','text',[]),
 ('Keyboard','keyboard.primary','Primary keyboard layout','choice',list(LAYOUTS)),
 ('Keyboard','keyboard.secondary','Second keyboard layout','choice',['none']+list(LAYOUTS)),
 ('Keyboard','keyboard.primaryVariant','Primary layout variant','text',[]),
 ('Keyboard','keyboard.secondaryVariant','Second layout variant','text',[]),
 ('Keyboard','keyboard.switchShortcut','Switch layouts with','choice',['alt-shift','ctrl-shift','caps-lock','none']),
 ('Keyboard','keyboard.repeatRate','Key repeat rate (per second)','number',[1,80,1]),
 ('Keyboard','keyboard.repeatDelay','Key repeat delay (ms)','number',[100,1000,25]),
 ('Keyboard','keyboard.numlock','Num Lock on startup','bool',[]),
 ('Mouse & touchpad','pointer.sensitivity','Pointer sensitivity','number',[-1,1,.05]),
 ('Mouse & touchpad','pointer.acceleration','Pointer acceleration','choice',['flat','adaptive']),
 ('Mouse & touchpad','pointer.naturalScroll','Natural mouse scrolling','bool',[]),
 ('Mouse & touchpad','pointer.scrollSpeed','Mouse scroll speed','number',[.1,5,.1]),
 ('Mouse & touchpad','pointer.leftHanded','Swap mouse buttons','bool',[]),
 ('Mouse & touchpad','pointer.touchpadNatural','Natural touchpad scrolling','bool',[]),
 ('Mouse & touchpad','pointer.tapToClick','Tap to click','bool',[]),
 ('Mouse & touchpad','pointer.disableWhileTyping','Disable touchpad while typing','bool',[]),
 ('Mouse & touchpad','pointer.touchpadScroll','Touchpad scroll speed','number',[.1,5,.1]),
 ('Windows','windows.innerGap','Gap between tiled windows (px per edge)','number',[0,50,1]),
 ('Windows','windows.outerGap','Screen-edge window margin (px)','number',[0,120,1]),
 ('Windows','windows.singleGap','Single-window margin (px)','number',[0,120,1]),
 ('Windows','windows.workspaceGap','Gap during workspace transitions (px)','number',[0,100,1]),
 ('Windows','windows.borderSize','Window border thickness (px)','number',[0,8,1]),
 ('Windows','windows.rounding','Window corner radius (px)','number',[0,40,1]),
 ('Game mode','gaming.enabled','Enable game mode','bool',[]),
 ('Wallpaper','wallpaper.folder','Wallpaper folder','text',[]),
 ('Default apps','applications.browser','Web browser (Super+W)','text',[]),
 ('Default apps','applications.fileExplorer','File explorer (Super+E)','text',[]),
 ('Default apps','applications.terminal','Terminal (Super+T)','text',[]),
 ('Default apps','applications.notepad','Notepad (Super+N)','text',[]),
 ('Island','island.spaceMode','Window placement','choice',['overlay','reserve']),
 ('Island','island.monitorMode','Show bar on','choice',['single','all']),
 ('Appearance','appearance.windowAnimationSpeed','Window animation duration (×100 ms)','number',[1,10,.5]),
 ('Bar','bar.scrollMediaTitle','Scroll long media titles','bool',[]),
 ('Bar','bar.audioVisualizer','Audio soundwave','bool',[]),
 ('Bar','bar.maxTrayIcons','Visible tray icons (0 = all)','number',[0,10,1]),
 ('Island','island.edge','Screen edge','choice',['top','bottom','left','right']),
 ('Island','island.align','Alignment','choice',['start','center','end']),
 ('Island','island.offset','Position offset','number',[-800,800,10]),
 ('Island','island.margin','Edge margin','number',[0,64,1]),
 ('Bar','bar.widthMode','Bar width','choice',['fixed','content']),
 ('Bar','island.width','Fixed bar length','number',[360,1600,10]),
 ('Island','island.thickness','Bar thickness','number',[36,80,1]),
 ('Island','island.dashboardWidth','Dashboard width','number',[560,1400,10]),
 ('Island','island.dashboardHeight','Dashboard height','number',[380,1000,10]),
 ('Island','island.monitor','Monitor (blank = main)','text',[]),
 ('Island','island.notch','Attach to screen edge','bool',[]),
 ('Island','island.autoHide','Auto-hide collapsed bar','bool',[]),
 ('Island','island.hideFullscreen','Hide bar in fullscreen','bool',[]),
 ('Appearance','appearance.source','Palette source','choice',['wallpaper','manual']),
 ('Appearance','appearance.accent','Manual accent (#RRGGBB)','color',[]),
 ('Appearance','appearance.mode','Appearance','choice',['dark','light','auto']),
 ('Appearance','appearance.opacity','Surface transparency / opacity','number',[.3,1,.01]),
 ('Appearance','appearance.glassEffect','Glass panel effect','bool',[]),
 ('Appearance','appearance.radius','Island corner radius','number',[0,40,1]),
 ('Appearance','appearance.cardRadius','Card corner radius','number',[0,30,1]),
 ('Appearance','appearance.font','Font family','text',[]),
 ('Appearance','appearance.fontSize','Font size','number',[10,20,1]),
 ('Appearance','appearance.animationMs','Animation duration (ms)','number',[0,400,10]),
 ('Appearance','appearance.reducedMotion','Reduced motion','bool',[]),
 ('Appearance','appearance.border','Surface borders','bool',[]),
 ('Bar','bar.workspaceCount','Workspace buttons','number',[1,10,1]),
 ('Bar','bar.clock24','24-hour clock','bool',[]),
 ('Bar','bar.showMediaTitle','Show media title','bool',[]),
 ('Wallpaper','wallpaper.paletteMonitor','Palette monitor (blank = main)','text',[]),
 ('Wallpaper','wallpaper.pauseFullscreen','Freeze video in fullscreen','bool',[]),
 ('Wallpaper','wallpaper.pauseCovered','Freeze when a window covers screen','bool',[]),
 ('Wallpaper','wallpaper.pauseBattery','Freeze while on battery','bool',[]),
 ('Wallpaper','wallpaper.lowBattery','Freeze below battery %','number',[0,50,1]),
 ('Wallpaper','wallpaper.hwdec','Hardware decoding','choice',['auto-safe','auto','vaapi','no']),
 ('Wallpaper','wallpaper.fit','Wallpaper fit','choice',['crop','fit','stretch']),
 ('Wallpaper','wallpaper.preset','Playback preset','choice',['efficient','balanced','quality']),
 ('Wallpaper','wallpaper.resumeDelay','Resume delay (seconds)','number',[0,5,.25]),
 ('Search','search.apps','Applications','bool',[]),
 ('Search','search.windows','Open windows','bool',[]),
 ('Search','search.actions','Shell actions','bool',[]),
 ('Search','search.calculator','Calculator','bool',[]),
 ('Search','search.limit','Maximum results','number',[4,30,1]),
 ('Notifications','notifications.position','Popup position','choice',['top-right','top-left','top-center','bottom-right','bottom-left','bottom-center','custom']),
 ('Notifications','notifications.monitor','Popup monitor (blank = island monitor)','text',[]),
 ('Notifications','notifications.margin','Popup edge margin','number',[0,100,1]),
 ('Notifications','notifications.x','Custom horizontal position (%)','number',[0,100,1]),
 ('Notifications','notifications.y','Custom vertical position (%)','number',[0,100,1]),
 ('Notifications','notifications.sound','Notification sound','bool',[]),
 ('Notifications','notifications.soundVolume','Sound volume','number',[0,1,.05]),
 ('Notifications','notifications.dnd','Do not disturb','bool',[]),
 ('Notifications','notifications.timeout','Banner duration (seconds)','number',[2,30,1]),
 ('Notifications','notifications.historyLimit','History limit','number',[10,200,10]),
 ('Notifications','notifications.usageAlerts','Resource usage alerts','bool',[]),
 ('Notifications','notifications.cpuThreshold','CPU alert limit (%)','number',[50,100,5]),
 ('Notifications','notifications.memoryThreshold','RAM alert limit (%)','number',[50,100,5]),
 ('Notifications','notifications.gpuThreshold','GPU alert limit (%)','number',[50,100,5]),
 ('Notifications','notifications.diskThreshold','Disk alert limit (%)','number',[50,99,5]),
 ('Notifications','notifications.alertCooldown','Alert cooldown (minutes)','number',[1,60,1]),
 ('Advanced','updates.automatic','Automatically check for shell updates','bool',[]),
 ('Game mode','replay.seconds','Replay buffer (seconds)','choice',['15','30','60','120','300']),
 ('Game mode','replay.profile','Replay quality','choice',['efficient','balanced','smooth']),
 ('Game mode','replay.audio','Replay system audio','bool',[]),
 ('Session','session.lockMinutes','Lock after minutes (0 = never)','number',[0,120,1]),
 ('Session','session.offMinutes','Display off after minutes (0 = off)','number',[0,180,1]),
 ('Session','session.suspendMinutes','Suspend after minutes (0 = off)','number',[0,240,1]),
]
CATALOG = [dict(section=s,key=k,label=l,kind=t,options=o,description=HELP[k]) for s,k,l,t,o in SCHEMA]

for row in CATALOG:
    if row['key'] in ('keyboard.primary','keyboard.secondary'):
        row['optionLabels']={code:info['label']+' ('+code+')' for code,info in LAYOUTS.items()}
        row['optionLabels']['none']='None'
    elif row['key']=='keyboard.switchShortcut':
        row['optionLabels']={'alt-shift':'Alt + Shift','ctrl-shift':'Ctrl + Shift','caps-lock':'Caps Lock','none':'No shortcut'}
    elif row['key']=='appearance.theme':
        row['optionLabels']={'slime':'Slime','legacy':'Legacy'}

CATALOG=settings_catalog(CATALOG,DEFAULTS)

def merge(base, update):
    out = copy.deepcopy(base)
    for k,v in update.items():
        if k not in out: raise ValueError(f'Unknown setting: {k}')
        out[k] = merge(out[k],v) if isinstance(v,dict) and isinstance(out[k],dict) and k not in ('outputs','sizes') else copy.deepcopy(v)
    return out

def get(cfg, key):
    for part in key.split('.'): cfg=cfg[part]
    return cfg

def validate(cfg):
    if cfg['version'] != 1: raise ValueError('Unsupported configuration version')
    for _,key,_,kind,opts in SCHEMA:
        value=get(cfg,key)
        if kind=='bool' and type(value) is not bool: raise ValueError(key)
        if kind in ('text','color') and (not isinstance(value,str) or len(value)>(512 if key=='appearance.mainIcon' else 256)): raise ValueError(key)
        if key=='appearance.mainIcon' and (not value.strip() or '\0' in value or '..' in value): raise ValueError('Invalid main icon')
        if key=='displays.main' and value and not re.fullmatch(r'[\w.:-]{1,80}',value): raise ValueError('Invalid main monitor')
        if kind=='color' and not re.fullmatch(r'#[0-9a-fA-F]{6}',value): raise ValueError('Use #RRGGBB')
        if kind=='choice' and value not in opts: raise ValueError(key)
        if kind=='number' and (type(value) not in (int,float) or not math.isfinite(value) or not opts[0]<=value<=opts[1]): raise ValueError(key)
    from special_workspaces import names
    names(cfg['workspaces']['names'])
    pins=cfg['dock']['pins']
    if not isinstance(pins,list) or len(pins)>16 or len(set(pins))!=len(pins) or any(not isinstance(p,str) or not p or len(p)>512 for p in pins):raise ValueError('Invalid dock pins')
    validate_desktop(cfg)
    for sect,allowed in [('dashboard',HOME_MODULES),('bar',BAR_MODULES)]:
        value=cfg[sect]['modules']
        if not isinstance(value,list) or any(x not in allowed for x in value) or len(set(value))!=len(value): raise ValueError('Invalid module list')
    # Upgrade the previous module-editor rail entry; layout editing remains in Settings.
    rail=cfg['dashboard']['rail']
    if isinstance(rail,list):
        rail=['tasks' if name=='modules' else name for name in rail]
        cfg['dashboard']['rail']=rail
    if not isinstance(rail,list) or set(rail)!=set(DEFAULTS['dashboard']['rail']) or len(rail)!=6: raise ValueError('Invalid navigation rail')
    if set(cfg['dashboard']['sizes']) != set(HOME_MODULES) or any(type(v) is not int or v not in (1,2,3,4) for v in cfg['dashboard']['sizes'].values()): raise ValueError('Invalid card sizes')
    outputs=cfg['wallpaper']['outputs']
    if not isinstance(outputs,dict) or len(outputs)>16: raise ValueError('Invalid outputs')
    for output,entry in outputs.items():
        if not re.fullmatch(r'[\w.:-]{1,80}',output): raise ValueError('Invalid monitor')
        if not isinstance(entry,dict) or set(entry)-{'path','poster'}: raise ValueError('Invalid wallpaper')
        if not isinstance(entry.get('path'),str) or not isinstance(entry.get('poster',''),str): raise ValueError('Invalid wallpaper path')
    return cfg

def atomic_json(path, data):
    path=Path(path); path.parent.mkdir(parents=True,exist_ok=True)
    fd,tmp=tempfile.mkstemp(prefix='.isle-',dir=path.parent)
    try:
        with os.fdopen(fd,'w') as f: json.dump(data,f,indent=2); f.flush(); os.fsync(f.fileno())
        os.replace(tmp,path)
    finally:
        if os.path.exists(tmp): os.unlink(tmp)

class Config:
    def __init__(self,path):
        self.path=Path(path);self._stamp=self.stamp();self.data=self.read()
    def read(self):
        if self.path.exists():return validate(merge(DEFAULTS,json.loads(self.path.read_text())))
        return copy.deepcopy(DEFAULTS)
    def stamp(self):
        try:
            st=self.path.stat();return (st.st_mtime_ns,st.st_ctime_ns,st.st_size,st.st_ino)
        except FileNotFoundError:return None
    def reload(self):
        stamp=self.stamp()
        if stamp==self._stamp:return False
        data=self.read();changed=data!=self.data
        self.data=data;self._stamp=stamp;return changed
    @contextmanager
    def writing(self):
        self.path.parent.mkdir(parents=True,exist_ok=True)
        with self.path.with_suffix('.lock').open('a') as guard:
            fcntl.flock(guard,fcntl.LOCK_EX)
            yield
    def change(self,key,value):
        # Each writer starts from the latest disk version, not its cached snapshot.
        with self.writing():
            data=self.read();parts=key.split('.');dest=data
            for part in parts[:-1]:
                if part not in dest or not isinstance(dest[part],dict):raise ValueError('Unknown setting')
                dest=dest[part]
            if parts[-1] not in dest:raise ValueError('Unknown setting')
            dest[parts[-1]]=value
            self._replace(data)
    def _replace(self,data):
        data=validate(merge(DEFAULTS,data))
        if self.path.exists():atomic_json(self.path.with_suffix('.backup.json'),self.read())
        atomic_json(self.path,data);self.data=data;self._stamp=None
    def replace(self,data):
        with self.writing():self._replace(data)

OPS={ast.Add:operator.add,ast.Sub:operator.sub,ast.Mult:operator.mul,ast.Div:operator.truediv,ast.Mod:operator.mod}
def calculate(text):
    if len(text)>100: raise ValueError('Expression too long')
    def visit(n):
        if isinstance(n,ast.Expression): return visit(n.body)
        if isinstance(n,ast.Constant) and type(n.value) in (int,float) and abs(n.value)<1e15: return n.value
        if isinstance(n,ast.UnaryOp) and isinstance(n.op,(ast.USub,ast.UAdd)): return -visit(n.operand) if isinstance(n.op,ast.USub) else visit(n.operand)
        if isinstance(n,ast.BinOp) and type(n.op) in OPS: return OPS[type(n.op)](visit(n.left),visit(n.right))
        raise ValueError('Unsupported expression')
    value=visit(ast.parse(text.lstrip('= '),mode='eval'))
    if not math.isfinite(value) or abs(value)>1e15: raise ValueError('Out of range')
    return f'{value:g}'

def pause_reasons(monitor,clients,policy,locked=False,on_battery=False,battery=100):
    reasons=[]
    if locked: reasons.append('session locked')
    if monitor.get('dpmsStatus') is False: reasons.append('display off')
    if on_battery and (policy['pauseBattery'] or battery<=policy['lowBattery']): reasons.append('battery policy')
    active={monitor.get('activeWorkspace',{}).get('id'),monitor.get('specialWorkspace',{}).get('id')}-{None,0}
    for c in clients:
        if c.get('monitor')!=monitor.get('id') or c.get('workspace',{}).get('id') not in active or c.get('hidden',False) or not c.get('mapped',True): continue
        # Hyprland fullscreen == 1 is maximized; == 2 is real fullscreen.
        if policy['pauseFullscreen'] and c.get('fullscreen',0)==2: reasons.append('fullscreen'); break
        if policy['pauseCovered']:
            w=monitor.get('width',0)/monitor.get('scale',1); h=monitor.get('height',0)/monitor.get('scale',1)
            if monitor.get('transform',0) in (1,3,5,7): w,h=h,w
            x,y=c.get('at',[0,0]); cw,ch=c.get('size',[0,0])
            if x<=monitor.get('x',0) and y<=monitor.get('y',0) and x+cw>=monitor.get('x',0)+w and y+ch>=monitor.get('y',0)+h:
                reasons.append('covered'); break
    return list(dict.fromkeys(reasons))

def palette(image_path, mode='dark', accent=None):
    if not accent:
        from PIL import Image
        im=Image.open(image_path).convert('RGB'); im.thumbnail((96,96))
        quant=im.quantize(colors=12).convert('RGB')
        choices=quant.getcolors(10000) or [(1,(185,160,247))]
        # Favor visible saturated hues over near-black wallpaper backgrounds.
        _,rgb=max(choices,key=lambda p: p[0]**.4 * (colorsys.rgb_to_hls(*(c/255 for c in p[1]))[2]+.1))
        h,_,s=colorsys.rgb_to_hls(*(c/255 for c in rgb))
        rgb=colorsys.hls_to_rgb(h,.72 if mode=='dark' else .40,max(.35,min(s,.8)))
        accent='#'+''.join(f'{round(c*255):02x}' for c in rgb)
    h,_,s=colorsys.rgb_to_hls(*(int(accent[i:i+2],16)/255 for i in (1,3,5)))
    def tint(l,sat=.16): return '#'+''.join(f'{round(c*255):02x}' for c in colorsys.hls_to_rgb(h,l,sat))
    return {'accent':accent,'background':tint(.085 if mode=='dark' else .95),'card':tint(.125 if mode=='dark' else .90),
            'text':'#f2eff9' if mode=='dark' else '#211e29','muted':'#aaa6bb' if mode=='dark' else '#605b70',
            'border':tint(.28 if mode=='dark' else .76),'mode':mode}
