"""Build idle policy: zero lock minutes disables every automatic lock trigger."""
import shlex

def idle_command(config, root):
    args=['swayidle','-w']
    lock=shlex.quote(str(root/'bin/isle-lock'))+' --automatic'
    ctl=shlex.quote(str(root/'bin/islectl'))
    if config['lockMinutes']>0:
        args+=['before-sleep',lock,'timeout',str(config['lockMinutes']*60),lock]
    if config['offMinutes']>0:
        args+=['timeout',str(config['offMinutes']*60),ctl+' dpms off','resume',ctl+' dpms on']
    if config['suspendMinutes']>0:
        args+=['timeout',str(config['suspendMinutes']*60),'systemctl suspend']
    return args if len(args)>2 else []
