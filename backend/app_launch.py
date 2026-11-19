"""Theme Gooba's shortcuts without changing another desktop session's defaults."""
import os
from pathlib import Path
from apps import resolve_application
from appearance import launch_environment

def launch_plan(value,role,config,env=None):
    env=dict(os.environ if env is None else env)
    theme=config/'cache/theme';name=Path(value).name.lower()
    env=launch_environment(config,env)
    env['GTK_THEME']='Gooba'
    env['XDG_DATA_DIRS']=str(config/'share')+':'+env.get('XDG_DATA_DIRS','/usr/local/share:/usr/share')
    if role=='terminal' and name in ('kitty','kitty.desktop'):
        # Last config wins over any older theme included in the user's kitty.conf.
        command=['kitty','--start-as','normal','--config',str(Path(env.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'kitty/kitty.conf'),
                 '--config',str(theme/'kitty.conf'),'-o','remember_window_size=no','-o','linux_display_server=wayland']
    elif role=='terminal' and name in ('foot','foot.desktop'):
        command=['foot','--config',str(theme/'foot-launch.ini')]
    else:command=resolve_application(value)
    return command,env
