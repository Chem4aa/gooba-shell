#!/usr/bin/env python3
"""User-only installation with an exact manifest and reversible backups."""
import argparse,datetime,json,os,shutil,subprocess,sys
from pathlib import Path
SOURCE=Path(__file__).resolve().parent

def exists(p): return p.exists() or p.is_symlink()
def remove(p):
    if p.is_symlink() or p.is_file(): p.unlink()
    elif p.is_dir(): shutil.rmtree(p)
def quote(value):
    import shlex
    return shlex.quote(str(value))

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--home',type=Path,default=Path.home(),help='Installation home (also useful for sandbox testing)')
    parser.add_argument('--integrate',action='store_true',help='Append a managed source block to the existing Hyprland config')
    parser.add_argument('--uninstall',action='store_true',help='Remove installed files and restore saved pre-install versions')
    args=parser.parse_args(); home=args.home.expanduser().resolve()
    config=Path(os.environ.get('XDG_CONFIG_HOME',home/'.config')) if home==Path.home() else home/'.config'
    data=Path(os.environ.get('XDG_DATA_HOME',home/'.local/share')) if home==Path.home() else home/'.local/share'
    base=config/'gooba-shell'; dest=base/'app'; manifest=base/'install.json'
    if args.uninstall:
        if not manifest.exists(): parser.error('No installation manifest')
        record=json.loads(manifest.read_text())
        for item in reversed(record['files']):
            target=Path(item['target']); backup=Path(item['backup']) if item['backup'] else None
            if item.get('managed_block') and target.exists():
                # Keep unrelated edits made after installation.
                text=target.read_text(); target.write_text(text.replace(item['managed_block'],''))
            else:
                remove(target)
                if backup and exists(backup): shutil.move(str(backup),str(target))
        manifest.unlink(); print('Uninstalled. Existing configuration restored; your Isle settings were retained.');return
    if manifest.exists(): parser.error('Already installed. Uninstall first to preserve the original backup chain.')
    stamp=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f'); backups=base/'backups/install'/stamp
    record={'version':1,'files':[]}
    def stage(target):
        target.parent.mkdir(parents=True,exist_ok=True); backup=None
        if exists(target):
            backups.mkdir(parents=True,exist_ok=True); backup=backups/str(len(record['files']));shutil.move(str(target),str(backup))
        record['files'].append({'target':str(target),'backup':str(backup) if backup else None})
    try:
        if dest==SOURCE or dest in SOURCE.parents: parser.error('Run installer from an extracted copy, not the installation directory')
        stage(dest);shutil.copytree(SOURCE,dest,symlinks=True,ignore=shutil.ignore_patterns('__pycache__','.git','*.pyc','tests','tools','docs'))
        for name in ('isle','islectl','gooba-ctl','isle-lock','isle-benchmark','gooba-files','gooba-wallpapers','gooba-media'):
            path=home/'.local/bin'/name;stage(path);path.symlink_to(dest/'bin'/name)
        desktop=data/'applications/gooba-files.desktop';stage(desktop)
        desktop.write_text('[Desktop Entry]\nType=Application\nName=Gooba Files\nComment=Files, tabs, split view, and previews\nExec="'+str(dest/'bin/gooba-files')+'" %u\nIcon=system-file-manager\nTerminal=false\nCategories=System;FileManager;\nMimeType=inode/directory;\n')
        sys.path.insert(0,str(SOURCE/"backend"))
        from media_library import desktop_entry
        media_desktop=data/'applications/gooba-media.desktop';stage(media_desktop);media_desktop.write_text(desktop_entry(dest))
        from gooba_icons import write_icons
        from core import palette
        stage(base/'share/icons/Gooba')
        write_icons(base,palette('',accent='#b9a0f7'))
        for name,target in [('Gooba',base/'share/icons/Gooba'),('GoobaCursors',dest/'assets/GoobaCursors')]:
            theme_link=data/'icons'/name;stage(theme_link);theme_link.symlink_to(target)
        quick=config/'quickshell/obsidian-isle';stage(quick);quick.symlink_to(dest)
        cfgdir=config/'hypr';cfgdir.mkdir(parents=True,exist_ok=True)
        lua=cfgdir/'obsidian-isle.lua';legacy=cfgdir/'obsidian-isle.conf'
        isle=quote(dest/'bin/isle');ctl=quote(dest/'bin/islectl');screenshot=quote(dest/'bin/isle-screenshot');app=quote(dest/'bin/isle-app')
        lua_text='-- gooba shell: generated integration for Hyprland 0.55+\n'
        lua_text+='local palette = '+json.dumps(str(base/'hypr/palette.lua'))+'\nlocal f = io.open(palette, \"r\")\nif f then f:close(); dofile(palette) end\n'
        lua_text+='hl.window_rule({name="gooba-terminals",match={class="^(kitty|foot)$"},tile=true,suppress_event="maximize fullscreen"})\n'
        lua_text+='hl.layer_rule({match={namespace="obsidian-capture"}, no_anim=true})\n'
        from motion import SHELL_RULES
        lua_text+=SHELL_RULES
        # Start after Wayland is ready; configuration parsing happens too early at login.
        lua_text+='hl.on("hyprland.start", function()\n    hl.exec_cmd('+json.dumps(isle)+')\nend)\n'
        for keys,cmd,flags in [('SUPER + Super_L',ctl+' toggle',', { release = true }'),('SUPER + SPACE',ctl+' toggle',''),('SUPER + CTRL + I',ctl+' panel settings',''),('SUPER + L',ctl+' lock',''),('SUPER + G',ctl+' panel gamebar',''),('SUPER + CTRL + S',ctl+' panel specials','')]:
            lua_text+='hl.unbind('+json.dumps(keys)+')\n'
            lua_text+='hl.bind('+json.dumps(keys)+', hl.dsp.exec_cmd('+json.dumps(cmd)+')'+flags+')\n'
        lua_text+='hl.unbind("Print")\nhl.bind("Print", hl.dsp.exec_cmd('+json.dumps(screenshot)+'), { release = true })\n'
        lua_text+='hl.unbind("SUPER + SHIFT + S")\nhl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd('+json.dumps(screenshot)+'), { release = true })\n'
        app_binds=[('W','browser'),('E','fileExplorer'),('T','terminal'),('N','notepad')]
        for key,role in app_binds:
            lua_text+='hl.unbind("SUPER + '+key+'")\nhl.bind("SUPER + '+key+'", hl.dsp.exec_cmd('+json.dumps(app+' '+role)+'))\n'
        internal=base/'hypr'; internal.mkdir(parents=True,exist_ok=True)
        sys.path.insert(0,str(SOURCE/'backend'))
        from core import Config, palette
        from fastfetch_theme import fastfetch_config
        from desktop_settings import desktop_config
        fetch=base/'cache/theme/fastfetch.json';stage(fetch)
        fetch.write_text(fastfetch_config(base,palette('',accent='#b9a0f7')))
        fetch_link=config/'fastfetch/config.jsonc';stage(fetch_link);fetch_link.symlink_to(fetch)
        preferences=internal/'preferences.lua';stage(preferences)
        preferences.write_text(desktop_config(Config(base/'settings.json').data))
        lua_text+='dofile('+json.dumps(str(preferences))+')\n'
        lua_text+='local displays = '+json.dumps(str(internal/'displays.lua'))+'\nlocal df = io.open(displays, "r")\nif df then df:close(); dofile(displays) end\n'
        stage(internal/'gooba-shell.lua'); (internal/'gooba-shell.lua').write_text(lua_text)
        stage(lua);lua.symlink_to(internal/'gooba-shell.lua')
        stage(internal/'gooba-shell.conf'); (internal/'gooba-shell.conf').touch()
        stage(legacy);legacy.symlink_to(internal/'gooba-shell.conf');legacy.write_text('# gooba shell: Hyprland <= 0.54\nlayerrule = noanim, obsidian-capture\nexec-once = '+isle+'\nbindr = SUPER, Super_L, exec, '+ctl+' toggle\nbind = SUPER, SPACE, exec, '+ctl+' toggle\nbind = SUPER CTRL, I, exec, '+ctl+' panel settings\nbind = SUPER, L, exec, '+ctl+' lock\nunbind = , Print\nbindr = , Print, exec, '+screenshot+'\nunbind = SUPER SHIFT, S\nbindr = SUPER SHIFT, S, exec, '+screenshot+'\n')
        with legacy.open('a') as f:
            for key,role in app_binds:f.write('unbind = SUPER, '+key+'\nbind = SUPER, '+key+', exec, '+app+' '+role+'\n')
        if args.integrate:
            target=cfgdir/('hyprland.lua' if (cfgdir/'hyprland.lua').exists() else 'hyprland.conf')
            if not target.exists(): raise RuntimeError('No existing Hyprland config. Start Hyprland once, then reinstall with --integrate.')
            prefix='--' if target.suffix=='.lua' else '#'
            block='\n'+prefix+' BEGIN GOOBA SHELL\n'+('dofile('+json.dumps(str(lua))+')' if target.suffix=='.lua' else 'source = '+str(legacy))+'\n'+prefix+' END GOOBA SHELL\n'
            backup=backups/'hyprland-original';backups.mkdir(parents=True,exist_ok=True);shutil.copy2(target,backup)
            record['files'].append({'target':str(target),'backup':str(backup),'managed_block':block})
            if target.suffix=='.lua':
                bootstrap='-- BEGIN GOOBA SHORTCUTS\nlocal goobaKeys = dofile('+json.dumps(str(dest/'config/hypr/shortcuts.lua'))+')\n-- END GOOBA SHORTCUTS\n'
                finish='\n-- BEGIN GOOBA SHORTCUTS FINISH\ngoobaKeys.finish()\n-- END GOOBA SHORTCUTS FINISH\n'
                record['files'].append({'target':str(target),'backup':None,'managed_block':bootstrap})
                record['files'].append({'target':str(target),'backup':None,'managed_block':finish})
                target.write_text(bootstrap+target.read_text()+block+finish)
            else:
                with target.open('a') as f:f.write(block)
        manifest.parent.mkdir(parents=True,exist_ok=True);manifest.write_text(json.dumps(record,indent=2))
    except Exception:
        for item in reversed(record['files']):
            target=Path(item['target'])
            if item.get('managed_block'):
                if target.exists(): target.write_text(target.read_text().replace(item['managed_block'],''))
            else:
                remove(target)
                if item['backup'] and exists(Path(item['backup'])): shutil.move(item['backup'],str(target))
        raise
    print('Installed gooba shell at '+str(dest))
    if not args.integrate:
        print('Add ONE integration line to your existing Hyprland config:')
        print('Lua 0.55+: dofile('+json.dumps(str(lua))+')')
        print('Legacy: source = '+str(legacy))
    print('Start now: '+str(home/'.local/bin/isle'))
    print('Existing settings: '+str(config/'gooba-shell/settings.json'))
    print('Uninstall: python3 '+quote(dest/'install.py')+' --uninstall')
if __name__=='__main__':main()
