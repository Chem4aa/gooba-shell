#!/usr/bin/env python3
"""Explicit administrator installation; never restarts the active login session."""
import argparse,json,os,shutil,datetime,pwd
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--user',required=True);p.add_argument('--restore',action='store_true');args=p.parse_args()
if os.geteuid()!=0:p.error('Administrator access is required; run using sudo.')
base=Path(pwd.getpwnam(args.user).pw_dir)/'.config/gooba-shell'
target=Path('/usr/local/share/gooba-greeter');config=Path('/etc/greetd/config.toml');backup=Path('/etc/greetd/config.toml.before-gooba')
if args.restore:
    if not backup.exists():p.error('No pre-Gooba backup exists')
    shutil.copy2(backup,config);print('Previous greeter restored. Takes effect on the next boot.');raise SystemExit
for name in ('Hyprland','quickshell','niri'):
    if not shutil.which(name):p.error('Required program is missing: '+name)
if not backup.exists():shutil.copy2(config,backup)
target.mkdir(parents=True,exist_ok=True);target.chmod(0o755)
for name in ('login.qml','hyprland.lua'):shutil.copyfile(Path(__file__).parent/name,target/name);(target/name).chmod(0o644)
try:theme=json.loads((base/'cache/palette.json').read_text())
except (OSError,ValueError):theme={}
theme.update(user=args.user,avatar=(base/'profile/avatar.png').exists())
if theme['avatar']:shutil.copyfile(base/'profile/avatar.png',target/'avatar.png');(target/'avatar.png').chmod(0o644)
(target/'theme.json').write_text(json.dumps(theme));(target/'theme.json').chmod(0o644)
config.write_text('[terminal]\nvt = 1\n\n[default_session]\ncommand = "/usr/bin/Hyprland --config /usr/local/share/gooba-greeter/hyprland.lua"\nuser = "greeter"\n')
print('Gooba greeter installed for the next boot. Both Hyprland and Niri are available. No service was restarted.')
print('To restore: sudo python3 '+str(Path(__file__).resolve())+' --user '+args.user+' --restore')
