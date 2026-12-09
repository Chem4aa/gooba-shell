#!/usr/bin/env python3
"""JSON-lines bridge between the Quickshell UI and desktop services."""
import asyncio
import collections
import configparser
import copy
import datetime
import getpass
import hashlib
import json
import os
import re
import shutil
import signal
import sys
import time
from pathlib import Path
from desktop_settings import desktop_config, settings_catalog
from audio_mixer import playback_streams, change_stream
from recording import Recorder
from replay import Replay
import shortcuts
import appearance
import social
from security_manager import Security
from updates import Updates
from displays import Displays
from profile_theme import set_picture, set_brand_icon, write_lock, sync_auth_assets
from greeter_manager import greeter_status
from usage_alerts import UsageAlerts
from notification_policy import game_visible
from weather import forecast
from special_workspaces import names as special_names, workspace_rows
from gaming import GameEffects
from notepad import Notes, session as note_session, remember_session, clipboard_image
from borders import border_config
from motion import SHELL_RULES
from theme_files import write_theme_files
from core import Config, DEFAULTS, CATALOG, ROOT, atomic_json, calculate, palette
from wallpaper import Wallpapers, run, VIDEO
from telemetry import gpu_stats, UsageMonitor
from tasks import TaskMonitor
from notification_sound import create_chime
from audio import audio_loop
from idle import idle_command
from apps import applications, resolve_application
from gallery import list_wallpapers, thumbnail
from annotations import screenshot_info, save_annotations
from audio_devices import parse_audio_devices, select_audio_device

CONFIG=Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'gooba-shell'
CACHE=CONFIG/'cache'
RUNTIME=Path(os.environ.get('XDG_RUNTIME_DIR',f'/tmp/obsidian-isle-{os.getuid()}'))/'obsidian-isle'

_EVENT_LISTENERS = []
_RECENT_EVENTS = collections.deque(maxlen=150)

SUPPORTED_OPS = [
    'activate', 'annotate', 'annotation-save', 'appearance-list', 'applications',
    'audio-default', 'audio-refresh', 'bluetooth', 'brand-icon-select', 'brightness',
    'bt-connect', 'bt-scan', 'calendar-event-set', 'calendar-events', 'config-catalog',
    'config-get', 'debug-events', 'debug-ops', 'debug-snapshot', 'devices',
    'displays-keep', 'displays-list', 'displays-preview', 'displays-revert', 'displays-status',
    'dock-pin', 'doctor', 'dpms', 'export', 'game-mode', 'greeter-set', 'greeter-status',
    'import', 'launch-role', 'lock', 'locked', 'media', 'mic', 'mic-volume', 'mute',
    'note-current', 'note-draft', 'note-open', 'note-paste', 'note-save', 'notes-session',
    'notes-session-save', 'notification-sound', 'notify-send', 'open', 'panel', 'ping',
    'placement-keep', 'placement-revert', 'power', 'profile-select', 'record-start',
    'record-status', 'record-stop', 'replay-save', 'replay-start', 'replay-status',
    'replay-stop', 'reset', 'screenshot', 'search', 'security-cancel', 'security-start',
    'security-status', 'seek', 'set', 'shell-restart', 'shortcut-set', 'shortcuts-list',
    'social-open', 'special-list', 'special-move', 'special-restore', 'special-toggle',
    'stream-mute', 'stream-volume', 'subscribe', 'task-end', 'tasks', 'toggle', 'ui-close',
    'update-check', 'update-install', 'update-status', 'usage', 'volume', 'wallpaper',
    'wallpaper-library', 'wallpaper-remove', 'weather', 'wifi', 'wifi-connect', 'workspace',
]

def emit(data):
    print(json.dumps(data,ensure_ascii=False),flush=True)
    is_audio_only = isinstance(data, dict) and len(data) == 1 and 'audioLevels' in data
    entry = {'ts': round(time.time(), 3), 'event': data}
    if not is_audio_only:
        _RECENT_EVENTS.append(entry)
    for fn in list(_EVENT_LISTENERS):
        try:
            fn(entry, is_audio_only)
        except Exception:
            pass


class Service:
    def __init__(self):
        for p in (CONFIG,CACHE,RUNTIME): p.mkdir(parents=True,exist_ok=True)
        RUNTIME.chmod(0o700)
        try: self.config=Config(CONFIG/'settings.json')
        except (ValueError,KeyError,TypeError,json.JSONDecodeError) as e:
            # Preserve malformed config, report it; do not silently overwrite it.
            self.config=Config(CONFIG/'recovery.json'); emit({'error':'Invalid settings.json; using recovery.json: '+str(e)})
        self.game=GameEffects(RUNTIME/"game-effects.json"); self.notes=Notes(CONFIG/"notes")
        self.recorder=Recorder(Path.home()/"Videos/Recordings",emit)
        self.replay=Replay(Path.home()/"Videos/Clips",RUNTIME,emit)
        self.displays=Displays(CONFIG,RUNTIME,run)
        self.updates=Updates(CONFIG,self.config,emit);self.security=Security(CONFIG,emit);self.usage=UsageMonitor();self.usage_alerts=UsageAlerts();self.tasks=TaskMonitor();self.last_chime=0;self.desktop_signature=None;self.animation_signature=None;self.border_signature=None;self.library_task=None
        self.wp=Wallpapers(RUNTIME,CACHE,emit); self.monitors=[]; self.clients=[]; self.state={}
        self.apps=applications(); self.open=False; self.locked=False; self.wake=asyncio.Event(); self.stop=asyncio.Event()
        self.wp_lock=asyncio.Lock(); self.lock=asyncio.Lock(); self.prev_cpu=None; self.pending=None; self.palette_key=None
        self.current_palette=palette('',accent='#b9a0f7'); self.idle=None; self.idle_signature=None
        self.modern_hypr=None; self.refresh_assets=True; self.last_stats=0; self.last_apps=0; self.search_rows=[]; self.last_state_json=None; self.started_at=time.monotonic(); self.primary_display_applied=''
    def emit_state(self):
        serialized=json.dumps(self.state,sort_keys=True)
        if serialized!=self.last_state_json:
            emit({'state':self.state}); self.last_state_json=serialized
    def send_config(self):
        emit({'config':self.config.data,'catalog':settings_catalog(CATALOG,self.config.data),'placementPending':self.pending is not None})
    async def checked(self,*args):
        out,err=await run(*args)
        if err: raise ValueError(err)
        return out
    async def dispatch(self,legacy,argument,expression):
        if self.modern_hypr is None:
            out,_=await run('hyprctl','-j','version')
            try:
                version=json.loads(out).get('tag','')
                match=re.search(r'(\d+)\.(\d+)',version)
                self.modern_hypr=not match or (int(match[1]),int(match[2]))>=(0,55)
            except ValueError: self.modern_hypr=True
        return await self.checked('hyprctl','dispatch',*([expression] if self.modern_hypr else [legacy,argument]))
    async def policy_loop(self):
        while not self.stop.is_set():
            try:
                await self.hypr()
                async with self.wp_lock:
                    await self.wp.sync(self.config.data,self.monitors,self.clients,self.locked or self.config.data['gaming']['enabled'] or not self.state.get('compositorConnected',False),self.state.get('onBattery',False),self.state.get('battery',100))
                self.state['players']=self.wp.status()
                self.state['monitors']=self.monitors
                self.state['social']=social.rows(self.apps,self.clients)
                self.state['windows']=[{'address':c['address'],'title':c.get('title',''),'class':c.get('class','')} for c in self.clients if c.get('mapped',True)]
                avatar_path=CONFIG/'profile/avatar.png'
                try: self.state['avatar']=avatar_path.as_uri()+'?v='+str(avatar_path.stat().st_mtime_ns)
                except OSError: self.state['avatar']=''
                self.state['gameActive']=game_visible(self.monitors,self.clients)
                self.state['fullscreenMonitors']=[m['name'] for m in self.monitors if any(c.get('fullscreen')==2 and c.get('monitor')==m['id'] and c.get('workspace',{}).get('id') in (m.get('activeWorkspace',{}).get('id'),m.get('specialWorkspace',{}).get('id')) for c in self.clients)]
                self.emit_state()
            except Exception as e: emit({'error':str(e)})
            try: await asyncio.wait_for(self.wake.wait(),.25 if any(p['resume_at'] is not None for p in self.wp.players.values()) else 3)
            except asyncio.TimeoutError: pass
            self.wake.clear()
    async def hypr_socket_query(self,cmd):
        sig=os.environ.get('HYPRLAND_INSTANCE_SIGNATURE','')
        if not sig: return None
        path=Path(os.environ.get('XDG_RUNTIME_DIR','/tmp'))/'hypr'/sig/'.socket.sock'
        if not path.exists(): return None
        writer=None
        try:
            reader,writer=await asyncio.wait_for(asyncio.open_unix_connection(str(path)),2)
            writer.write(cmd.encode()); await writer.drain()
            data=await asyncio.wait_for(reader.read(),5)
            return data.decode(errors='replace').strip()
        except (OSError,asyncio.TimeoutError): return None
        finally:
            if writer:
                writer.close()
                try: await writer.wait_closed()
                except OSError: pass
    async def hypr(self):
        # Never turn missing/unparseable compositor state into 'safe to resume'.
        sm,sc=await asyncio.gather(self.hypr_socket_query('j/monitors'),self.hypr_socket_query('j/clients'))
        if sm is not None and sc is not None: m,c=(sm,''),(sc,'')
        else: m,c=await asyncio.gather(run('hyprctl','-j','monitors'),run('hyprctl','-j','clients'))
        try:
            if m[1] or c[1]: raise ValueError()
            monitors=json.loads(m[0]); clients=json.loads(c[0])
            if not isinstance(monitors,list) or not isinstance(clients,list): raise ValueError()
            self.monitors=monitors; self.clients=clients; self.state['compositorConnected']=True
        except (ValueError,TypeError): self.state['compositorConnected']=False
    async def main_keyboard_info(self, force=False):
        now = time.monotonic()
        if not force and getattr(self, 'main_keyboard', None) and now - getattr(self, 'main_keyboard_checked', 0) < 1.5:
            return self.main_keyboard, getattr(self, 'main_keymap', None)
        self.main_keyboard_checked = now
        out, err = await run('hyprctl', '-j', 'devices')
        if err or not out:
            return getattr(self, 'main_keyboard', None), getattr(self, 'main_keymap', None)
        try:
            kbds = json.loads(out).get('keyboards', [])
        except (ValueError, TypeError, AttributeError):
            return getattr(self, 'main_keyboard', None), getattr(self, 'main_keymap', None)
        chosen = next((k for k in kbds if k.get('main')), None) or (kbds[0] if kbds else None)
        if chosen and chosen.get('name'):
            self.main_keyboard = chosen['name']
            self.main_keymap = chosen.get('active_keymap') or None
            if getattr(self, 'last_layout', None) is None and self.main_keymap:
                self.last_layout = self.main_keymap
        return getattr(self, 'main_keyboard', None), getattr(self, 'main_keymap', None)

    async def play_notification_sound(self, volume, sound_file=''):
        path = None
        if sound_file:
            candidate = Path(str(sound_file).replace('file://', '')).expanduser()
            if candidate.is_file() and candidate.suffix.lower() in ('.wav', '.ogg', '.oga', '.mp3', '.flac', '.opus'):
                path = candidate
        if path is None:
            path = create_chime(CACHE / 'notification.wav')
        if shutil.which('pw-play'):
            await run('pw-play', '--media-role', 'Notification', '--latency', '30ms', '--volume', str(volume), str(path), timeout=4)
        elif shutil.which('paplay'):
            await run('paplay', '--volume', str(int(65536 * volume)), str(path), timeout=4)

    async def hypr_events(self):
        await self.main_keyboard_info(force=True)
        while not self.stop.is_set():
            sig=os.environ.get('HYPRLAND_INSTANCE_SIGNATURE','')
            path=Path(os.environ.get('XDG_RUNTIME_DIR','/tmp'))/'hypr'/sig/'.socket2.sock'
            try:
                reader,writer=await asyncio.open_unix_connection(str(path))
                try:
                    while data:=await reader.readline():
                        event,_,payload=data.decode(errors='replace').strip().partition('>>')
                        if event=='activelayout':
                            kbd,_,layout=payload.partition(',')
                            if layout and layout!=getattr(self,'last_layout',None):
                                main_kbd,main_km=await self.main_keyboard_info(force=True)
                                if not main_kbd or kbd==main_kbd or (main_km and layout==main_km):
                                    self.last_layout=layout;emit({'layoutChanged':layout})
                        if event=='configreloaded': self.main_keyboard=None; self.main_keymap=None; self.animation_signature=None; self.border_signature=None; self.desktop_signature=None; self.appearance_signature=None; self.game.reloaded()
                        if event in ('fullscreen','activewindow','activewindowv2','workspace','workspacev2','focusedmon','monitoradded','monitoraddedv2','monitorremoved','movewindow','movewindowv2','openwindow','closewindow','activespecial','activespecialv2','dpms'):
                            self.wake.set()
                finally: writer.close(); await writer.wait_closed()
            except (OSError,ValueError): pass
            await asyncio.sleep(2)
    async def desktop_preferences(self):
        code=desktop_config(self.config.data)
        if code==self.desktop_signature:return
        path=CONFIG/'hypr/preferences.lua';path.parent.mkdir(parents=True,exist_ok=True)
        tmp=path.with_suffix('.tmp');tmp.write_text(code);tmp.replace(path)
        if not self.state.get('compositorConnected'):return
        previous=getattr(self,'desktop_values',{}) if self.desktop_signature is not None else {}
        changed=[key for key in ('keyboard','pointer','windows') if previous.get(key)!=self.config.data[key]]
        await self.checked('hyprctl','eval',desktop_config(self.config.data,changed))
        self.desktop_values={key:copy.deepcopy(self.config.data[key]) for key in ('keyboard','pointer','windows')}
        self.desktop_signature=code

    async def appearance_preferences(self):
        prefs=self.config.data['appearance']
        signature=tuple(prefs.get(k) for k in ('iconTheme','cursorTheme','cursorSize','font','fontSize'))+(self.current_palette.get('accent'),self.current_palette.get('text'))
        if signature==getattr(self,'appearance_signature',None):return
        if signature!=getattr(self,'appearance_assets_signature',None):
            icons=await asyncio.to_thread(appearance.write_preferences,CONFIG,prefs,[a.get('icon','') for a in self.apps]+['audio-volume-high','text-x-python','application-pdf','video-x-generic','audio-x-generic'])
            emit({'themeIcons':icons})
            self.appearance_assets_signature=signature
        if not self.state.get('compositorConnected'):return
        if prefs.get('cursorTheme'):
            await self.checked('hyprctl','setcursor',prefs['cursorTheme'],str(prefs['cursorSize']))
        # Standard toolkit preferences let GTK applications follow the selection.
        if shutil.which('gsettings'):
            values={'icon-theme':prefs['iconTheme'],'font-name':prefs['font']+' '+str(prefs['fontSize'])}
            if prefs.get('cursorTheme'):values.update({'cursor-theme':prefs['cursorTheme'],'cursor-size':prefs['cursorSize']})
            for key,value in values.items():
                await self.checked('gsettings','set','org.gnome.desktop.interface',key,json.dumps(value) if isinstance(value,str) else str(value))
        self.appearance_signature=signature

    async def window_animations(self):
        prefs=self.config.data['appearance']
        signature=(prefs['windowAnimationSpeed'],prefs['reducedMotion'])
        if signature==self.animation_signature or not self.state.get('compositorConnected'): return
        speed=float(signature[0]); enabled='false' if signature[1] else 'true'
        code='hl.curve("isleWindow", {type="bezier", points={{0.16,1},{0.3,1}}})\n'
        for leaf,factor in [('windowsIn',1),('windowsOut',.8),('windowsMove',1)]:
            code+=f'hl.animation({{leaf="{leaf}",enabled={enabled},speed={speed*factor},bezier="isleWindow"}})\n'
        _,err=await run('hyprctl','eval',code+SHELL_RULES)
        if err:raise ValueError(err)
        self.animation_signature=signature

    async def window_borders(self):
        signature=(self.current_palette['accent'],self.current_palette['border'])
        if signature==self.border_signature or not self.state.get('compositorConnected'): return
        code=border_config(self.current_palette)
        # Persist the palette so compositor startup/reload has matching colors immediately.
        target=CONFIG/'hypr/palette.lua';target.parent.mkdir(parents=True,exist_ok=True)
        tmp=target.with_suffix('.tmp');tmp.write_text(code);tmp.replace(target)
        _,err=await run('hyprctl','eval',code)
        if err:raise ValueError(err)
        self.border_signature=signature

    async def stats(self):
        try: has_backlight=any(Path('/sys/class/backlight').iterdir())
        except OSError: has_backlight=False
        calls=[
            run('wpctl','get-volume','@DEFAULT_AUDIO_SINK@'),
            run('playerctl','metadata','--format','{{status}}\t{{title}}\t{{artist}}\t{{mpris:artUrl}}\t{{mpris:length}}\t{{position}}'),
            run('nmcli','-t','-f','WIFI','general'),
            run('bluetoothctl','show'),
            run('wpctl','get-volume','@DEFAULT_AUDIO_SOURCE@'),
        ]
        if has_backlight: calls.append(run('brightnessctl','-m'))
        results=await asyncio.gather(*calls)
        volume,media,wifi,bt,mic=results[:5]
        bright=results[5] if has_backlight else ('','none')
        match=re.search(r'Volume:\s+([\d.]+)',volume[0]); self.state['volume']=float(match[1]) if match else 0
        micmatch=re.search(r'Volume:\s+([\d.]+)',mic[0]); self.state['micVolume']=float(micmatch[1]) if micmatch else 0
        self.state['micMuted']='MUTED' in mic[0];self.state['micAvailable']=not bool(mic[1])
        self.state['muted']='MUTED' in volume[0]; self.state['audioAvailable']=not bool(volume[1])
        parts=media[0].split('\t'); self.state['media']={'status':parts[0] if len(parts)>1 else '', 'title':parts[1] if len(parts)>1 else 'Nothing playing','artist':parts[2] if len(parts)>2 else '', 'art':parts[3] if len(parts)>3 else ''}
        try: self.state['media']['length']=int(parts[4])/1000000 if len(parts)>4 and parts[4] else 0
        except ValueError: self.state['media']['length']=0
        try: self.state['media']['position']=int(parts[5])/1000000 if len(parts)>5 and parts[5] else 0
        except ValueError: self.state['media']['position']=0
        self.state['wifi']=wifi[0]=='enabled'; self.state['bluetooth']='Powered: yes' in bt[0]
        self.state['networkAvailable']=not bool(wifi[1]); self.state['bluetoothAvailable']=not bool(bt[1])
        bmatch=re.search(r'(\d+)%',bright[0]); self.state['brightness']=int(bmatch[1]) if bmatch else -1
        batteries=[]; on_battery=False
        for p in Path('/sys/class/power_supply').glob('*'):
            try:
                if (p/'type').read_text().strip()=='Battery':
                    batteries.append(int((p/'capacity').read_text())); on_battery |= (p/'status').read_text().strip()=='Discharging'
            except OSError: pass
        self.state['battery']=round(sum(batteries)/len(batteries)) if batteries else -1; self.state['onBattery']=on_battery
        try:
            with open('/proc/stat','r') as f: cpu=list(map(int,f.readline().split()[1:9]))
            total=sum(cpu); idle=cpu[3]+cpu[4]
            self.state['cpu']=round(100*(1-(idle-self.prev_cpu[1])/max(1,total-self.prev_cpu[0]))) if self.prev_cpu else 0; self.prev_cpu=(total,idle)
            mem={}
            with open('/proc/meminfo','r') as f:
                for line in f:
                    k,_,v=line.partition(':')
                    if k in ('MemTotal','MemAvailable'):
                        mem[k]=int(v.split()[0])
                        if len(mem)==2: break
            self.state['memory']=round(100*(1-mem['MemAvailable']/mem['MemTotal']))
        except (OSError,ValueError,KeyError): pass
        self.state['gpus']=gpu_stats()
        try:
            st=os.statvfs('/')
            total=st.f_blocks*st.f_frsize
            self.state['disk']=round(100*(1-(st.f_bavail*st.f_frsize)/total)) if total>0 else None
        except OSError: self.state['disk']=None
        self.state['user']=getpass.getuser(); self.state['hostname']=os.uname().nodename
        for alert in self.usage_alerts.check(self.config.data['notifications'],self.state):
            emit({'usageAlert':alert})
    async def assets(self):
        outputs=copy.deepcopy(self.config.data['wallpaper']['outputs']); posters={}
        for name,entry in outputs.items():
            try: posters[name]=await self.wp.poster(entry['path'])
            except (ValueError,OSError) as e: emit({'error':str(e)})
        if outputs!=self.config.data['wallpaper']['outputs']:return
        self.state['posters']=posters; self.refresh_assets=False
        self.palette_key=None
    async def theme(self):
        cfg=self.config.data; app=cfg['appearance']; mode=app['mode']
        if mode=='auto': mode='light' if 7<=datetime.datetime.now().hour<19 else 'dark'
        posters=self.state.get('posters',{}); monitor=cfg['wallpaper']['paletteMonitor'] or (cfg.get('displays') or {}).get('main','')
        poster=posters.get(monitor,next(iter(posters.values()),''))
        key=(poster,app['source'],app['accent'],mode)
        if key==self.palette_key: return
        try: self.current_palette=await asyncio.to_thread(palette,poster,mode,app['accent'] if app['source']=='manual' or not poster else None)
        except (OSError,ValueError): self.current_palette=palette('',mode,app['accent'])
        self.palette_key=key; atomic_json(CACHE/'palette.json',self.current_palette)
        emit({'palette':self.current_palette})
        theme_dir=CACHE/'theme'; theme_dir.mkdir(parents=True,exist_ok=True)
        c=self.current_palette
        (theme_dir/'kitty.conf').write_text('background '+c['background']+'\nforeground '+c['text']+'\nselection_background '+c['accent']+'\nselection_foreground '+c['background']+'\nactive_tab_background '+c['accent']+'\nactive_tab_foreground '+c['background']+'\n')
        (theme_dir/'gtk-colors.css').write_text('@define-color accent_color '+c['accent']+';\n@define-color accent_bg_color '+c['accent']+';\n@define-color window_bg_color '+c['background']+';\n@define-color window_fg_color '+c['text']+';\n')
        await asyncio.to_thread(write_theme_files,CONFIG,CACHE,c)
    async def idle_setup(self):
        cfg=self.config.data['session']; signature=json.dumps(cfg)
        if self.idle_signature==signature and (self.idle is None or self.idle.returncode is None): return
        if self.idle:
            if self.idle.returncode is None:
                self.idle.terminate()
                try:await asyncio.wait_for(self.idle.wait(),2)
                except asyncio.TimeoutError:self.idle.kill();await self.idle.wait()
            self.idle=None
        args=idle_command(cfg,ROOT)
        if args and not shutil.which('swayidle'):raise ValueError('Install swayidle to apply idle timers')
        if args:
            self.idle=await asyncio.create_subprocess_exec(*args,stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL)
        self.idle_signature=signature
    def reload_settings(self):
        if self.config.reload():
            self.refresh_assets=True;self.send_config();self.wake.set()
    async def maintain(self,name,callback):
        # A disconnected device or a bad wallpaper must not block unrelated settings.
        try:await callback()
        except Exception as error:emit({'error':name+': '+str(error)})
    async def apply_preferences(self):
        for name,callback in [('Theme',self.theme),('Appearance assets',self.appearance_preferences),('Keyboard, mouse and windows',self.desktop_preferences),('Window borders',self.window_borders),('Idle timers',self.idle_setup),('Window animations',self.window_animations)]:
            await self.maintain(name,callback)
        if self.state.get('compositorConnected'):
            await self.maintain('Game mode',lambda:self.game.apply(self.config.data['gaming']['enabled'],run))
            main_mon=str((self.config.data.get('displays') or {}).get('main') or '')
            if main_mon and main_mon!=self.primary_display_applied and shutil.which('xrandr') and os.environ.get('DISPLAY'):
                self.primary_display_applied=main_mon
                asyncio.create_task(run('xrandr','--output',main_mon,'--primary',timeout=3))
    async def cycle(self):
        while not self.stop.is_set():
            # Slow telemetry/poster decoding runs without holding the settings lock.
            if time.monotonic()-self.last_stats>(2 if self.open else 30 if self.config.data['gaming']['enabled'] else 10):
                await self.maintain('Telemetry',self.stats);self.last_stats=time.monotonic()
            if self.refresh_assets:await self.maintain('Wallpaper',self.assets)
            async with self.lock:
                try:self.reload_settings()
                except Exception as error:emit({'error':'Settings file: '+str(error)})
                await self.apply_preferences()
                if self.replay.busy() and (self.locked or not self.state.get('compositorConnected') or self.replay.monitor not in [m['name'] for m in self.monitors]):
                    await self.replay.stop();emit({'notice':'Instant Replay stopped because the session locked or its display disconnected.'})
                try:
                    if self.pending and time.monotonic()>=self.pending['deadline']:
                        self.config.change('island',self.pending['old']);self.pending=None;self.send_config()
                except Exception as error:emit({'error':'Placement revert: '+str(error)})
                self.emit_state()
            if time.monotonic()-self.last_apps>120:
                await self.maintain('Application list',self.refresh_applications)
            await asyncio.sleep(1)
    async def refresh_applications(self):
        self.apps=await asyncio.to_thread(applications);self.last_apps=time.monotonic()
    async def change_setting(self,msg):
        key=msg.get('key','');value=msg.get('value');saved=False
        try:
            if key in ('appearance.iconTheme','appearance.cursorTheme','appearance.font'):await asyncio.to_thread(appearance.validate_selection,key,value,CACHE)
            if key.startswith('applications.'):resolve_application(value)
            if key in ('keyboard.primary','keyboard.secondary'):
                keyboard=copy.deepcopy(self.config.data['keyboard']);keyboard[key.split('.')[1]]=value
                keyboard['primaryVariant' if key.endswith('primary') else 'secondaryVariant']=''
                if keyboard['primary']==keyboard['secondary']:keyboard['secondary']='none';keyboard['secondaryVariant']=''
                self.config.change('keyboard',keyboard)
            else:self.config.change(key,value)
            saved=True
            if key.startswith('island.'):
                self.pending=None
            self.send_config();self.wake.set()
            group=key.split('.')[0]
            if group in ('keyboard','pointer','windows'):
                await self.desktop_preferences()
                if not self.state.get('compositorConnected'):raise ValueError('Hyprland is disconnected; saved preferences will retry when it reconnects')
            elif group=='session':await self.idle_setup()
            elif group=='appearance':
                await self.theme();await self.window_borders();await self.window_animations()
                await self.appearance_preferences()
                if not self.state.get('compositorConnected'):raise ValueError('Hyprland is disconnected; saved appearance will apply when it reconnects')
            elif group=='wallpaper':
                self.refresh_assets=True;await self.theme()
            elif group=='displays':
                await self.theme()
                main_mon=str((self.config.data.get('displays') or {}).get('main') or '')
                if main_mon and shutil.which('xrandr') and os.environ.get('DISPLAY'):
                    asyncio.create_task(run('xrandr','--output',main_mon,'--primary',timeout=3))
            emit({'settingResult':{'key':key,'id':msg.get('id'),'saved':True,'error':''}})
        except Exception as error:
            self.send_config()
            emit({'settingResult':{'key':key,'id':msg.get('id'),'saved':saved,'error':str(error)}})
    def search(self,q):
        q=q.strip(); opts=self.config.data['search']; rows=[]
        if opts['calculator']:
            try: rows.append({'kind':'calculation','id':calculate(q),'title':calculate(q),'detail':'Copy result'})
            except (ValueError,SyntaxError,ZeroDivisionError,OverflowError): pass
        if q:
            if opts['apps']: rows+=self.apps
            if opts['windows']: rows += [{'kind':'window','id':c['address'],'title':c.get('title',''),'detail':c.get('class','')} for c in self.clients]
            if opts['actions']: rows += [{'kind':'action','id':v,'title':k,'detail':'Shell action'} for k,v in [('Computer usage','usage'),('Weather','weather'),('Game bar','gamebar'),('Special workspaces','specials'),('Notepad','notepad'),('Toggle game mode','game-mode'),('Settings','settings'),('Sound settings','sound'),('Wi-Fi and Bluetooth','devices'),('Wallpapers','wallpaper'),('Notifications','notifications'),('Lock screen','lock'),('Session controls','session'),('Home dashboard','home'),('Task manager','tasks')]]
            rows=[r for r in rows if r['kind']=='calculation' or all(w in (r['title']+' '+r['detail']).lower() for w in q.lower().split())]
            rows.sort(key=lambda r: (r['kind']!='calculation',not r['title'].lower().startswith(q.lower()),r['title'].lower()))
        self.search_rows=rows[:int(opts['limit'])]; emit({'results':self.search_rows,'query':q})
    async def command(self,msg):
        async with self.lock:
            self.reload_settings()
            op=msg.get('op'); val=msg.get('value'); key=msg.get('key','')
            if op=='shell-restart':
                if self.replay.busy() or self.updates.state['busy'] or self.recorder.status()['active'] or self.displays.pending() or self.pending:
                    emit({'restartError':'Turn off Instant Replay and finish updates, recording or pending display/placement changes before restarting.'})
                else:
                    emit({'shellRestart':True});self.stop.set()
            elif op=='update-status':self.updates.publish()
            elif op=='update-check':self.updates.start('check')
            elif op=='update-install':
                if self.replay.busy() or self.recorder.status()['active'] or self.displays.pending() or self.pending:raise ValueError('Turn off Instant Replay, finish recording and confirm pending display changes before updating.')
                self.updates.start('install',str(val))
            elif op=='appearance-list':
                try:emit({'appearanceAssets':await asyncio.to_thread(appearance.catalog,CACHE),'appearanceError':''})
                except Exception as error:emit({'appearanceError':str(error)})
            elif op=='social-open':
                if val not in social.SERVICES:raise ValueError('Unknown social service')
                await self.hypr()
                target=social.window(val,self.clients);app=social.client(val,self.apps)
                if target:
                    address=target['address']
                    await self.dispatch('focuswindow','address:'+address,'hl.dsp.focus({ window = '+json.dumps('address:'+address)+' })')
                else:
                    command=['gio','launch',app['id']] if app else ['xdg-open',social.SERVICES[val]['url']]
                    await asyncio.create_subprocess_exec(*command,stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL,start_new_session=True)
                emit({'ui':'close'})
            elif op in ('toggle','panel'):
                await self.hypr()
                monitor=str(msg.get('monitor') or '') or next((m['name'] for m in self.monitors if m.get('focused')), '')
                emit({'ui':op,'panel':val or 'home','monitor':monitor})
            elif op=='ui-close':
                emit({'ui':'close'})
            elif op=='notify-send':
                summary=str(msg.get('summary') or val or 'Gooba Shell')[:160]
                body=str(msg.get('body') or '')[:500]
                app_name=str(msg.get('app') or 'gooba-ctl')[:60]
                icon=str(msg.get('icon') or 'dialog-information')[:80]
                silent=bool(msg.get('silent',False))
                sound_file=str(msg.get('soundFile') or '')
                payload={'id':-int(time.time()*1000),'app':app_name,'summary':summary,'body':body,'icon':icon,'image':'','silent':silent}
                if sound_file: payload['soundFile']=sound_file
                emit({'debugNotify':payload})
            elif op=='weather':
                if not getattr(self,'weather_task',None) or self.weather_task.done():
                    self.weather_task=asyncio.create_task(self.load_weather())
            elif op in ('displays-list','displays-status','displays-preview','displays-keep','displays-revert'):
                if op=='displays-preview':await self.displays.preview(msg.get('displays'))
                elif op=='displays-keep':await self.displays.keep()
                elif op=='displays-revert':await self.displays.revert()
                data={'displayPreview':self.displays.pending()}
                if op!='displays-status':data['displays']=await self.displays.read()
                emit(data)
            elif op=='shortcuts-list':emit({'shortcuts':shortcuts.rows(CONFIG)})
            elif op=='shortcut-set':
                paths=[CONFIG/'shortcuts.json',CONFIG/'hypr/shortcuts-overrides.lua']
                old={p:p.read_bytes() if p.exists() else None for p in paths}
                try:
                    shortcuts.save(CONFIG,msg.get('id'),val)
                    # Reload is asynchronous. Wait for the compositor's end-of-config
                    # acknowledgement, then validate structured errors, not display text.
                    stamp=(CONFIG/'hypr/shortcuts-applied.tsv').stat().st_mtime_ns if (CONFIG/'hypr/shortcuts-applied.tsv').exists() else 0
                    await self.checked('hyprctl','reload')
                    for attempt in range(30):
                        applied=CONFIG/'hypr/shortcuts-applied.tsv'
                        if applied.exists() and applied.stat().st_mtime_ns!=stamp:break
                        await asyncio.sleep(.1)
                    errors=json.loads(await self.checked('hyprctl','-j','configerrors'))
                    if errors:raise ValueError('Hyprland rejected the change: '+str(errors))
                    shortcuts.verify_applied(CONFIG,msg.get('id'),stamp)
                except Exception:
                    for p,data in old.items():
                        if data is None:p.unlink(missing_ok=True)
                        else:p.write_bytes(data)
                    await run('hyprctl','reload')
                    raise
                emit({'shortcuts':shortcuts.rows(CONFIG),'notice':'Shortcut updated'})
            elif op=='audio-refresh': await self.audio_refresh()
            elif op in ('stream-volume','stream-mute'):
                await change_stream(msg,run);await self.audio_refresh()
            elif op=='replay-start':
                if self.recorder.status()['active'] or self.recorder.stopping:raise ValueError('Stop recording before enabling Instant Replay; only one encoder runs at a time.')
                if self.locked:raise ValueError('Unlock the session before starting replay')
                await self.hypr();monitor=str(msg.get('monitor',''))
                if monitor not in [m['name'] for m in self.monitors]:raise ValueError('Select a connected monitor')
                prefs=self.config.data['replay'];emit({'ui':'close'})
                await asyncio.sleep(.35)
                await self.replay.start(monitor,int(prefs['seconds']),prefs['profile'],prefs['audio'])
            elif op=='replay-stop':await self.replay.stop()
            elif op=='replay-save':self.replay.save()
            elif op=='replay-status':self.replay.publish()
            elif op=='record-start':
                if self.replay.busy():raise ValueError('Turn off Instant Replay before starting a separate recording.')
                await self.hypr();monitor=str(msg.get('monitor',''))
                if monitor not in [m['name'] for m in self.monitors]:raise ValueError('Select a connected monitor')
                emit({'ui':'close'})
                await asyncio.sleep(.05 if self.config.data["gaming"]["enabled"] or self.config.data["appearance"]["reducedMotion"] else self.config.data["appearance"]["animationMs"]*.0016+.05)
                await self.recorder.start(monitor,bool(msg.get('audio',True)))
            elif op=='record-stop': await self.recorder.stop()
            elif op=='record-status':emit({'recording':self.recorder.status()})
            elif op=='screenshot':
                emit({'ui':'close'});await asyncio.sleep(.05 if self.config.data["gaming"]["enabled"] or self.config.data["appearance"]["reducedMotion"] else self.config.data["appearance"]["animationMs"]*.0016+.05)
                await asyncio.create_subprocess_exec(str(ROOT/'bin/isle-screenshot'),stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL)
            elif op=='special-list':
                await self.hypr();emit({'specialWorkspaces':workspace_rows(self.config.data['workspaces']['names'],self.clients)})
            elif op in ('special-toggle','special-move','special-restore'):
                await self.hypr();name=str(val)
                if name not in special_names(self.config.data['workspaces']['names']):raise ValueError('Unknown special workspace')
                if op=='special-toggle':
                    await self.dispatch('togglespecialworkspace',name,'hl.dsp.workspace.toggle_special('+json.dumps(name)+')')
                else:
                    if op=='special-move':
                        raw=await self.checked('hyprctl','-j','activewindow');client=json.loads(raw)
                    else:client=next((c for c in self.clients if c['address']==msg.get('address') and c.get('workspace',{}).get('name')=='special:'+name),None)
                    if not client or client.get('class','').startswith('org.quickshell') or not any(c['address']==client.get('address') for c in self.clients):raise ValueError('No application window selected')
                    active=next((m.get('activeWorkspace',{}).get('id') for m in self.monitors if m.get('focused')),None)
                    if op=='special-restore' and active is None:raise ValueError('No active workspace')
                    target='special:'+name if op=='special-move' else str(active)
                    await self.dispatch('movetoworkspacesilent',target+',address:'+client['address'], 'hl.dsp.window.move({workspace='+json.dumps(target)+',window='+json.dumps('address:'+client['address'])+',follow=false})')
                emit({'ui':'close','specialWorkspaces':workspace_rows(self.config.data['workspaces']['names'],self.clients)})
            elif op=='dock-pin':
                ident=str(val);pins=list(self.config.data['dock']['pins'])
                if ident in pins:pins.remove(ident)
                else:
                    if not any(a['id']==ident for a in self.apps):raise ValueError('Unknown application')
                    pins.append(ident)
                self.config.change('dock.pins',pins);self.send_config()
            elif op=='launch-role':
                if val not in ('browser','fileExplorer','terminal','notepad'):raise ValueError('Invalid default app')
                await asyncio.create_subprocess_exec(str(ROOT/'bin/isle-app'),val,stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL)
                emit({'ui':'close'})
            elif op=='profile-select':
                if not getattr(self,'profile_task',None) or self.profile_task.done():self.profile_task=asyncio.create_task(self.select_profile())
            elif op=='brand-icon-select':
                if not getattr(self,'brand_icon_task',None) or self.brand_icon_task.done():self.brand_icon_task=asyncio.create_task(self.select_brand_icon())
            elif op in ('note-current','notes-session'): emit({'noteSession':note_session(self.notes)})
            elif op=='notes-session-save':remember_session(self.notes,msg)
            elif op=='note-paste':emit({'notePaste':{'tabId':msg.get('tabId'),'position':msg.get('position',0),'image':await clipboard_image(self.notes)}})
            elif op=='note-draft': self.notes.remember(msg)
            elif op=='note-open': emit({'note':dict(await asyncio.to_thread(self.notes.open,str(val)),tabId=msg.get('tabId'))})
            elif op=='note-save': emit({'noteSaved':dict(await asyncio.to_thread(self.notes.save,msg),tabId=msg.get('tabId')),'notice':'Note saved'})
            elif op=='game-mode':
                self.config.change('gaming.enabled',not self.config.data['gaming']['enabled']);self.send_config()
            elif op=='usage':emit({'usage':self.usage.sample()})
            elif op=='calendar-events':
                cpath=CONFIG/'calendar.json'
                try:data=json.loads(cpath.read_text()) if cpath.is_file() else {}
                except (OSError,ValueError):data={}
                emit({'calendarEvents':data if isinstance(data,dict) else {}})
            elif op=='calendar-event-set':
                key=str(msg.get('date','')).strip(); label=str(msg.get('label','')).strip()[:80]
                if not re.fullmatch(r'\d{4}-\d{2}-\d{2}',key): raise ValueError('Expected YYYY-MM-DD date')
                cpath=CONFIG/'calendar.json'
                try:data=json.loads(cpath.read_text()) if cpath.is_file() else {}
                except (OSError,ValueError):data={}
                if not isinstance(data,dict): data={}
                if label: data[key]={'label':label,'kind':'custom'}
                else: data.pop(key,None)
                atomic_json(cpath,data)
                emit({'calendarEvents':data})
            elif op=='greeter-status':
                emit({'greeter':await asyncio.to_thread(greeter_status)})
            elif op=='greeter-set':
                enable=bool(msg.get('enabled'))
                if enable and not msg.get('confirmed'):
                    raise ValueError('Confirm replacing your current default greeter first')
                asyncio.create_task(self.apply_greeter(enable))
            elif op=='open': self.open=bool(val)
            elif op=='tasks': emit({'tasks':await asyncio.to_thread(self.tasks.sample)})
            elif op=='task-end':
                if not msg.get('confirmed'):raise ValueError('Confirm before ending a process')
                try: await asyncio.to_thread(self.tasks.terminate,msg['pid'],msg['start'])
                except ProcessLookupError: raise ValueError('Process has already exited')
                emit({'notice':'Termination requested','tasks':await asyncio.to_thread(self.tasks.sample)})
            elif op=='notification-sound':
                prefs=self.config.data['notifications']
                if prefs['sound'] and not prefs['dnd'] and prefs['soundVolume']>0 and time.monotonic()-self.last_chime>.25:
                    self.last_chime=time.monotonic()
                    asyncio.create_task(self.play_notification_sound(prefs['soundVolume'], str(msg.get('file',''))))
            elif op=='search': self.search(str(val))
            elif op=='activate':
                kind=msg['kind']; ident=str(val)
                if kind=='app' and ident=='gooba-notepad':emit({'ui':'panel','panel':'notepad'})
                elif kind=='app' and ident in ('gooba-files','gooba-media'):
                    emit({'ui':'close'})
                    await asyncio.create_subprocess_exec(str(ROOT/'bin'/ident),stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL,start_new_session=True)
                elif kind=='app' and any(a['id']==ident for a in self.apps):
                    emit({'ui':'close'})
                    # Desktop applications may inherit stdout. Do not wait for a
                    # pipe held by the launched app before dismissing Spotlight.
                    await asyncio.create_subprocess_exec('gio','launch',ident,stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL,start_new_session=True)
                elif kind=='window' and any(c['address']==ident for c in self.clients): await self.dispatch('focuswindow','address:'+ident,'hl.dsp.focus({ window = '+json.dumps('address:'+ident)+' })'); emit({'ui':'close'})
                elif kind=='action':
                    if ident=='game-mode':
                        self.config.change('gaming.enabled',not self.config.data['gaming']['enabled']);self.send_config()
                    elif ident=='lock': await self.start_lock()
                    elif ident in ('usage','home','settings','wallpaper','notifications','session','tasks','sound','devices','notepad','gamebar','specials','weather'): emit({'ui':'panel','panel':ident})
                elif kind=='calculation':
                    p=await asyncio.create_subprocess_exec('wl-copy',stdin=asyncio.subprocess.PIPE); await p.communicate(ident.encode())
            elif op=='set':await self.change_setting(msg)
            elif op=='placement-keep': self.pending=None; self.send_config()
            elif op=='placement-revert':
                if self.pending: self.config.change('island',self.pending['old']); self.pending=None; self.send_config()
            elif op=='wallpaper-library':
                if self.library_task:self.library_task.cancel()
                self.library_task=asyncio.create_task(self.wallpaper_library())
            elif op=='annotate':
                emit({'annotation':await asyncio.to_thread(screenshot_info,str(val))})
            elif op=='annotation-save':
                path=await asyncio.to_thread(save_annotations,str(val),msg.get('strokes',[]))
                process=await asyncio.create_subprocess_exec('wl-copy','--type','image/png',stdin=asyncio.subprocess.PIPE)
                await process.communicate(path.read_bytes())
                emit({'annotationSaved':str(path),'notice':'Annotated copy saved'+(' and copied to clipboard' if process.returncode==0 else '')})
            elif op=='wallpaper':
                names=[m['name'] for m in self.monitors] if msg['monitor']=='*' else [msg['monitor']]
                if not names: raise ValueError('No connected monitors available')
                path=str(Path(val).expanduser().resolve()); poster=await self.wp.poster(path)
                outputs=copy.deepcopy(self.config.data['wallpaper']['outputs'])
                for name in names: outputs[name]={'path':path,'poster':poster}
                self.config.change('wallpaper.outputs',outputs); self.refresh_assets=True; self.send_config(); emit({'wallpaperApplied':path})
                self.wake.set()
            elif op=='wallpaper-remove':
                outputs=copy.deepcopy(self.config.data['wallpaper']['outputs'])
                names=[m['name'] for m in self.monitors] if val=='*' else [str(val)]
                for name in names: outputs.pop(name,None)
                self.config.change('wallpaper.outputs',outputs); self.refresh_assets=True; self.send_config()
                self.wake.set()
            elif op=='workspace':
                monitor=msg.get('monitor','')
                if monitor and any(m['name']==monitor for m in self.monitors):
                    await self.dispatch('focusmonitor',monitor,'hl.dsp.focus({ monitor = '+json.dumps(monitor)+' })')
                await self.dispatch('workspace',str(int(val)),'hl.dsp.focus({ workspace = '+str(int(val))+' })')
            elif op=='dpms' and val in ('on','off'): await self.dispatch('dpms',val,'hl.dsp.dpms({ action = '+json.dumps('enable' if val=='on' else 'disable')+' })')
            elif op=='volume': await self.checked('wpctl','set-volume','-l','1.0','@DEFAULT_AUDIO_SINK@',str(max(0,min(1,float(val)))))
            elif op=='mute': await self.checked('wpctl','set-mute','@DEFAULT_AUDIO_SINK@','toggle')
            elif op=='mic-volume': await self.checked('wpctl','set-volume','-l','1.0','@DEFAULT_AUDIO_SOURCE@',str(max(0,min(1,float(val)))))
            elif op=='mic': await self.checked('wpctl','set-mute','@DEFAULT_AUDIO_SOURCE@','toggle')
            elif op=='media' and val in ('play-pause','next','previous'): await self.checked('playerctl',val)
            elif op=='seek': await self.checked('playerctl','position',str(max(0,float(val))))
            elif op=='wifi': await self.checked('nmcli','radio','wifi','on' if val else 'off')
            elif op=='bluetooth': await self.checked('bluetoothctl','power','on' if val else 'off')
            elif op=='brightness': await self.checked('brightnessctl','set',str(max(1,min(100,int(val))))+'%')
            elif op=='devices': await self.devices()
            elif op=='applications':
                await self.refresh_applications()
                emit({'applications':sorted(self.apps,key=lambda a:a['title'].casefold())})
            elif op=='audio-default':
                try: await select_audio_device(val,run)
                finally: await self.audio_refresh()
            elif op=='wifi-connect':
                args=['nmcli','device','wifi','connect',str(val)]
                if msg.get('password'): args+=['password',str(msg['password'])]
                await self.checked(*args)
            elif op=='bt-connect':
                if not re.fullmatch(r'[0-9A-Fa-f:]{17}',str(val)): raise ValueError('Invalid Bluetooth address')
                action=msg.get('action','connect')
                if action not in ('connect','disconnect','pair','trust'): raise ValueError('Invalid Bluetooth action')
                await self.checked('bluetoothctl',action,val)
            elif op=='bt-scan':
                asyncio.create_task(run('bluetoothctl','--timeout','12','scan','on',timeout=15))
            elif op=='lock': await self.start_lock()
            elif op=='locked':
                self.locked=bool(val)
                if self.locked and self.replay.busy():await self.replay.stop()
            elif op=='power' and val in ('suspend','hibernate','reboot','poweroff','logout'):
                if not msg.get('confirmed'): raise ValueError('Confirmation required')
                if val=='logout': await self.checked('hyprctl','eval','hl.dispatch(hl.dsp.exit())')
                else: await self.checked('systemctl',val)
            elif op=='export': atomic_json(Path(str(val)).expanduser(),self.config.data); emit({'notice':'Configuration exported'})
            elif op=='import':
                data=json.loads(Path(str(val)).expanduser().read_text()); old=copy.deepcopy(self.config.data['island']); self.config.replace(data)
                self.pending={'old':old,'deadline':time.monotonic()+20}; self.refresh_assets=True; self.send_config()
            elif op=='reset':
                old=copy.deepcopy(self.config.data['island']); self.config.replace(DEFAULTS); self.pending={'old':old,'deadline':time.monotonic()+20}; self.refresh_assets=True; self.send_config()
            elif op=='security-status':self.security.publish()
            elif op=='security-start':self.security.start(val,msg.get('path',''))
            elif op=='security-cancel':await self.security.cancel()
            elif op=='doctor': emit({'diagnostics':self.diagnostics()})
            else: raise ValueError('Unknown operation: '+str(op))
            self.last_stats=0; self.wake.set()
    async def select_profile(self):
        emit({'ui':'close'})
        name,error=await run('zenity','--file-selection','--title=Choose your Gooba profile picture','--file-filter=Images | *.png *.jpg *.jpeg *.webp',timeout=120)
        try:
            if name and not error:
                avatar=await asyncio.to_thread(set_picture,CONFIG,name)
                write_lock(CONFIG);self.state['avatar']=avatar.as_uri()+'?v='+str(avatar.stat().st_mtime_ns);self.emit_state()
        except Exception as e:emit({'error':str(e)})
        emit({'ui':'panel','panel':'home'})

    async def select_brand_icon(self):
        name,error=await run('zenity','--file-selection','--title=Choose your main shell icon','--file-filter=Images | *.png *.svg *.jpg *.jpeg *.webp',timeout=120)
        try:
            if name and not error:
                uri=await asyncio.to_thread(set_brand_icon,CONFIG,name)
                async with self.lock:
                    self.config.change('appearance.mainIcon',uri)
                    self.send_config()
                    emit({'notice':'Main shell icon updated'})
        except Exception as e:emit({'error':str(e)})

    async def load_weather(self):
        emit({'weatherLoading':True,'weatherError':''})
        try:
            data=await asyncio.to_thread(forecast,copy.deepcopy(self.config.data['weather']),CACHE/'weather.json')
            emit({'weather':data})
        except Exception as e:emit({'weather':{},'weatherError':str(e)})
        finally:emit({'weatherLoading':False})

    async def start_lock(self):
        await asyncio.create_subprocess_exec(str(ROOT/'bin/isle-lock'),stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.DEVNULL)
        emit({'ui':'close'})
    async def wallpaper_library(self):
        emit({'wallpaperLibrary':[],'wallpaperLoading':True,'wallpaperLibraryError':''})
        try:
            folder,files=await asyncio.to_thread(list_wallpapers,self.config.data['wallpaper']['folder'])
            rows=[]
            last_emit=0.0
            for path in files:
                row={'path':str(path),'name':path.name,'video':path.suffix.lower() in VIDEO,'preview':'','error':''}
                try:
                    poster=await self.wp.poster(str(path))
                    row['preview']=await asyncio.to_thread(thumbnail,poster,path,CACHE)
                except (ValueError,OSError) as error:row['error']=str(error)
                rows.append(row)
                now=time.monotonic()
                if now-last_emit>=0.12:
                    emit({'wallpaperLibrary':list(rows)})
                    last_emit=now
            emit({'wallpaperLibrary':list(rows),'wallpaperLoading':False})
        except (ValueError,OSError) as error:emit({'wallpaperLoading':False,'wallpaperLibraryError':str(error)})

    async def apply_greeter(self, enable):
        cur = await asyncio.to_thread(greeter_status)
        emit({'greeter': dict(cur, busy=True, error='')})
        if not shutil.which('pkexec'):
            emit({'greeter': dict(cur, busy=False, error='pkexec is required to change /etc/greetd/config.toml.')})
            return
        script = str(ROOT / 'bin/install-gooba-greeter')
        flag = '--enable' if enable else '--disable'
        user = getpass.getuser()
        proc = await asyncio.create_subprocess_exec(
            'pkexec', script, flag, '--user', user,
            stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE
        )
        out_b, err_b = await proc.communicate()
        fresh = await asyncio.to_thread(greeter_status)
        if proc.returncode == 0:
            try:
                await asyncio.to_thread(sync_auth_assets, CONFIG)
            except OSError:
                pass
            notice = 'Gooba Greeter is configured as default. Reboot (logging out alone reuses the running greetd daemon) to load it.' if enable else (
                f"Restored {fresh.get('activeGreeter') or 'previous greeter'} in /etc/greetd/config.toml. Reboot to apply."
            )
            emit({'greeter': fresh, 'notice': notice})
        else:
            err_msg = (err_b.decode(errors='replace').strip() or out_b.decode(errors='replace').strip())
            if proc.returncode in (126, 127):
                err_msg = 'Administrator authentication was cancelled.'
            elif not err_msg:
                err_msg = f'Greeter update failed (exit {proc.returncode}).'
            emit({'greeter': dict(fresh, error=err_msg), 'error': err_msg})

    async def audio_refresh(self):
        status,error=await run('wpctl','status')
        emit({'audioDevices':parse_audio_devices(status)})
        try:emit({'audioStreams':await playback_streams(run),'audioError':error or ''})
        except (ValueError,KeyError,TypeError) as e:emit({'audioStreams':[],'audioError':str(e)})

    async def devices(self):
        sinks,wifi,bt=await asyncio.gather(run('wpctl','status'),run('nmcli','-t','--escape','no','-f','SSID,SIGNAL,SECURITY','device','wifi','list'),run('bluetoothctl','devices'))
        devices=parse_audio_devices(sinks[0])
        networks=[]; seen=set()
        for line in wifi[0].splitlines():
            parts=line.rsplit(':',2)
            if len(parts)==3 and parts[0] and parts[0] not in seen: networks.append({'ssid':parts[0],'signal':parts[1],'security':parts[2]}); seen.add(parts[0])
        bluetooth=[]
        for line in bt[0].splitlines():
            parts=line.split(' ',2)
            if len(parts)==3: bluetooth.append({'address':parts[1],'name':parts[2]})
        emit({'devices':{'audio':devices,'wifi':networks,'bluetooth':bluetooth}})
    def diagnostics(self):
        return {'commands':{k:bool(shutil.which(k)) for k in ['quickshell','cava','hyprctl','grim','slurp','pw-play','ffmpeg','wpctl','playerctl','nmcli','bluetoothctl','brightnessctl','swayidle','hyprlock','gio','wl-copy']},'players':self.wp.status(),'compositorConnected':self.state.get('compositorConnected',False),'config':str(self.config.path),'logs':str(CACHE),'sessionLocked':self.locked}
    def _version(self):
        try: return (ROOT/'VERSION').read_text().strip()
        except OSError: return '0.0.0-dev'

    def _config_lookup(self, key=''):
        if not key:
            return {'config': self.config.data}
        cur = self.config.data
        for part in str(key).split('.'):
            if isinstance(cur, dict) and part in cur:
                cur = cur[part]
            else:
                raise ValueError('Unknown setting key: ' + str(key))
        from setting_help import HELP
        meta = next((row for row in settings_catalog(CATALOG, self.config.data) if row.get('key') == key), None)
        return {'key': key, 'value': cur, 'help': HELP.get(key, ''), 'meta': meta}

    def _debug_snapshot(self, section=''):
        full = {
            'version': self._version(),
            'pid': os.getpid(),
            'uptimeSec': round(time.monotonic() - self.started_at, 2),
            'socket': str(RUNTIME / 'control.sock'),
            'compositorConnected': self.state.get('compositorConnected', False),
            'locked': self.locked,
            'open': self.open,
            'placementPending': self.pending is not None,
            'displayPreview': self.displays.pending(),
            'state': self.state,
            'palette': self.current_palette,
            'config': self.config.data,
            'diagnostics': self.diagnostics(),
            'greeter': greeter_status(),
            'updates': dict(self.updates.state),
            'security': dict(self.security.state) if hasattr(self.security, 'state') else {},
            'replay': self.replay.status() if hasattr(self.replay, 'status') else {},
            'recording': self.recorder.status(),
        }
        if section:
            if section not in full:
                raise ValueError('Unknown snapshot section: ' + str(section))
            return {section: full[section]}
        return full

    async def _serve_subscribe(self, msg, writer):
        filt = set(msg.get('filter') or [])
        include_audio = bool(msg.get('includeAudioLevels', False)) or ('audioLevels' in filt)
        queue = asyncio.Queue(maxsize=256)

        def listener(entry, is_audio_only):
            if is_audio_only and not include_audio:
                return
            ev = entry.get('event')
            if filt and isinstance(ev, dict) and not (set(ev.keys()) & filt):
                return
            if queue.full():
                try: queue.get_nowait()
                except asyncio.QueueEmpty: pass
            try: queue.put_nowait(entry)
            except asyncio.QueueFull: pass

        _EVENT_LISTENERS.append(listener)
        try:
            writer.write((json.dumps({'ok': True, 'subscribed': True, 'filter': sorted(filt)}, ensure_ascii=False) + '\n').encode())
            await writer.drain()
            while not self.stop.is_set():
                try:
                    entry = await asyncio.wait_for(queue.get(), 1.0)
                except asyncio.TimeoutError:
                    if writer.is_closing():
                        break
                    continue
                writer.write((json.dumps(entry, ensure_ascii=False) + '\n').encode())
                await writer.drain()
        except (ConnectionResetError, BrokenPipeError, OSError):
            pass
        finally:
            if listener in _EVENT_LISTENERS:
                _EVENT_LISTENERS.remove(listener)

    async def client(self,reader,writer):
        try:
            line=await asyncio.wait_for(reader.readline(),5)
            if not line:
                return
            msg=json.loads(line)
            if not isinstance(msg, dict):
                raise ValueError('Expected JSON object')
            op=msg.get('op')
            if op=='subscribe':
                await self._serve_subscribe(msg, writer)
                return
            t0=time.monotonic()
            want_reply=bool(msg.get('reply', False))
            if op=='ping':
                data={'pid':os.getpid(),'version':self._version(),'uptimeSec':round(time.monotonic()-self.started_at,2),'socket':str(RUNTIME/'control.sock'),'compositorConnected':self.state.get('compositorConnected',False),'locked':self.locked,'open':self.open,'subscribers':len(_EVENT_LISTENERS)}
                writer.write((json.dumps({'ok':True,'data':data,'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return
            if op=='debug-snapshot':
                data=await asyncio.to_thread(self._debug_snapshot, str(msg.get('section') or msg.get('value') or ''))
                writer.write((json.dumps({'ok':True,'data':data,'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return
            if op=='debug-events':
                limit=max(1,min(150,int(msg.get('limit') or msg.get('value') or 25)))
                filt=set(msg.get('filter') or [])
                items=list(_RECENT_EVENTS)
                if filt:
                    items=[e for e in items if isinstance(e.get('event'),dict) and (set(e['event'].keys()) & filt)]
                writer.write((json.dumps({'ok':True,'data':items[-limit:],'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return
            if op=='debug-ops':
                writer.write((json.dumps({'ok':True,'data':{'ops':SUPPORTED_OPS,'count':len(SUPPORTED_OPS)},'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return
            if op=='config-get':
                self.reload_settings()
                data=self._config_lookup(str(msg.get('key') or msg.get('value') or ''))
                writer.write((json.dumps({'ok':True,'data':data,'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return
            if op=='config-catalog':
                self.reload_settings()
                rows=settings_catalog(CATALOG,self.config.data)
                sec=str(msg.get('section') or msg.get('value') or '').strip().lower()
                if sec: rows=[r for r in rows if sec in str(r.get('section','')).lower() or sec in str(r.get('key','')).lower()]
                writer.write((json.dumps({'ok':True,'data':rows,'durationMs':round((time.monotonic()-t0)*1000,2)},ensure_ascii=False)+'\n').encode()); await writer.drain(); return

            captured=[]
            expect_key=str(msg.get('expectKey') or '')
            wait_ms=max(0,min(10000,int(msg.get('waitMs') or 0)))
            got_expect=asyncio.Event()

            def cap_listener(entry, is_audio_only):
                if is_audio_only: return
                ev=entry.get('event')
                captured.append(ev)
                if expect_key and isinstance(ev,dict) and expect_key in ev:
                    got_expect.set()

            if want_reply:
                _EVENT_LISTENERS.append(cap_listener)
            try:
                await self.command(msg)
                if want_reply and wait_ms>0 and (not expect_key or not got_expect.is_set()):
                    try: await asyncio.wait_for(got_expect.wait(), wait_ms/1000.0)
                    except asyncio.TimeoutError: pass
            finally:
                if want_reply and cap_listener in _EVENT_LISTENERS:
                    _EVENT_LISTENERS.remove(cap_listener)

            elapsed=round((time.monotonic()-t0)*1000,2)
            if op=='doctor':
                resp={'ok':True,'data':self.diagnostics()}
                if want_reply: resp.update(events=captured,durationMs=elapsed)
            elif want_reply:
                merged={}
                for ev in captured:
                    if isinstance(ev,dict): merged.update(ev)
                resp={'ok':True,'data':merged,'events':captured,'durationMs':elapsed}
            else:
                resp={'ok':True}
            writer.write((json.dumps(resp,ensure_ascii=False)+'\n').encode()); await writer.drain()
        except Exception as e:
            try:
                writer.write((json.dumps({'ok':False,'error':str(e)},ensure_ascii=False)+'\n').encode()); await writer.drain()
            except OSError:
                pass
        finally:
            try: writer.close(); await writer.wait_closed()
            except OSError: pass
    async def stdin(self):
        reader=asyncio.StreamReader(limit=16*1024*1024); protocol=asyncio.StreamReaderProtocol(reader)
        await asyncio.get_running_loop().connect_read_pipe(lambda:protocol,sys.stdin)
        while line:=await reader.readline():
            msg={}
            try:
                msg=json.loads(line);await self.command(msg)
            except Exception as e:
                if isinstance(msg,dict) and msg.get('op')=='set':emit({'settingResult':{'key':msg.get('key'),'id':msg.get('id'),'saved':False,'error':str(e)}})
                else:emit({'error':str(e)})
        self.stop.set()
    async def main(self):
        # flock prevents two shells sharing player lifecycle or the control socket.
        import fcntl
        self.lockfile=(RUNTIME/'service.lock').open('w'); fcntl.flock(self.lockfile,fcntl.LOCK_EX|fcntl.LOCK_NB)
        socket=RUNTIME/'control.sock'; socket.unlink(missing_ok=True)
        server=None
        if '--stdio-only' not in sys.argv:
            server=await asyncio.start_unix_server(self.client,path=str(socket)); socket.chmod(0o600)
        self.send_config(); emit({'palette':self.current_palette,'displayPreview':self.displays.pending(),'greeter':greeter_status()})
        loop=asyncio.get_running_loop()
        for sig in (signal.SIGTERM,signal.SIGINT): loop.add_signal_handler(sig,self.stop.set)
        self.updates.publish();self.replay.publish()
        tasks=[asyncio.create_task(self.updates.loop()),asyncio.create_task(self.policy_loop()),asyncio.create_task(self.cycle()),asyncio.create_task(self.hypr_events()),asyncio.create_task(self.stdin()),asyncio.create_task(audio_loop(self.config,RUNTIME,emit))]
        await self.stop.wait()
        if self.library_task:tasks.append(self.library_task)
        if getattr(self,'profile_task',None):tasks.append(self.profile_task)
        for task in tasks: task.cancel()
        await asyncio.gather(*tasks,return_exceptions=True)
        if self.idle and self.idle.returncode is None:self.idle.terminate();await self.idle.wait()
        await self.updates.close()
        await self.security.cancel()
        await self.replay.stop()
        await self.recorder.stop()
        await self.wp.close()
        try:await self.game.apply(False,run)
        except Exception as e:emit({"error":str(e)})
        if server:
            server.close(); await server.wait_closed(); socket.unlink(missing_ok=True)

if __name__=='__main__':
    try: asyncio.run(Service().main())
    except BlockingIOError: print('gooba shell is already running',file=sys.stderr); sys.exit(1)
