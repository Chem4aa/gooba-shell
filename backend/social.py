"""Launch supported social clients without collecting account credentials."""
from pathlib import Path
SERVICES={
 'discord':{'name':'Discord','url':'https://discord.com/app','ids':{'discord','discord-canary','discord-ptb','com.discordapp.Discord'}},
 'teams':{'name':'Microsoft Teams','url':'https://teams.microsoft.com/','ids':{'teams','teams-for-linux','com.github.IsmaelMartinez.teams_for_linux','ms-teams'}}
}
def client(service,apps):
    spec=SERVICES[service]
    return next((a for a in apps if Path(a['id']).stem.casefold() in {v.casefold() for v in spec['ids']}),None)
def window(service,windows):
    ids={v.casefold() for v in SERVICES[service]['ids']}
    return next((w for w in windows if w.get('class','').casefold() in ids),None)
def rows(apps,windows):
    return [dict(id=key,name=value['name'],installed=client(key,apps) is not None,running=window(key,windows) is not None) for key,value in SERVICES.items()]
