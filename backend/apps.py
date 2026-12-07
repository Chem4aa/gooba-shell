"""Desktop application discovery and shell shortcut defaults."""
import configparser
import os
import shutil
import shlex
from functools import lru_cache
from pathlib import Path

def roles_for(entry):
    categories=set(entry.get('Categories','').split(';'))
    mimes=set(entry.get('MimeType','').split(';'))
    try:command=shlex.split(entry.get('Exec',''))
    except ValueError:command=[]
    roles=[]
    if 'WebBrowser' in categories or mimes.intersection({'x-scheme-handler/http','x-scheme-handler/https'}):roles.append('browser')
    if 'FileManager' in categories or ('inode/directory' in mimes and not categories.intersection({'Development','IDE','TextEditor'})):roles.append('fileExplorer')
    # Daemon helpers (foot --server) do not open a usable terminal window.
    if 'TerminalEmulator' in categories and '--server' not in command:roles.append('terminal')
    if 'TextEditor' in categories:roles.append('notepad')
    return roles

@lru_cache(maxsize=2048)
def _metadata(path,mtime,size,inode,ctime):
    parser=configparser.ConfigParser(interpolation=None,strict=False)
    parser.read(path)
    return dict(parser['Desktop Entry'])

def desktop_metadata(path):
    stat=path.stat()
    # Including inode and ctime catches atomic replacements and same-size edits.
    return _metadata(str(path),stat.st_mtime_ns,stat.st_size,stat.st_ino,stat.st_ctime_ns)

def applications():
    entries=[{'kind':'app','id':'gooba-media','title':'Gooba Media','detail':'Videos, music, photos and playlists','icon':'applications-multimedia','roles':[]},{'kind':'app','id':'gooba-notepad','title':'Gooba Notepad','detail':'Notes and plain text files','icon':'accessories-text-editor','roles':['notepad']},{'kind':'app','id':'gooba-files','title':'Gooba Files','detail':'Browse files, tabs, split view and previews','icon':'system-file-manager','roles':['fileExplorer']}];seen={'gooba-files.desktop','gooba-media.desktop'}
    roots=[Path(os.environ.get('XDG_DATA_HOME',Path.home()/'.local/share'))]+[Path(p) for p in os.environ.get('XDG_DATA_DIRS','/usr/local/share:/usr/share').split(':')]
    desktop=set(os.environ.get('XDG_CURRENT_DESKTOP','Hyprland').split(':'))
    for root in roots:
        folder=root/'applications'
        for path in sorted(folder.rglob('*.desktop')):
            appid=str(path.relative_to(folder)).replace('/','-')
            if appid in seen:continue
            seen.add(appid)
            try:
                raw=desktop_metadata(path)
                # ConfigParser keys are case-insensitive; normalize once for role rules.
                a={key:raw.get(key.lower(),'') for key in ('Type','Hidden','NoDisplay','OnlyShowIn','NotShowIn','TryExec','Name','Comment','Icon','Categories','MimeType','Exec')}
                if a['Type']!='Application' or a['Hidden']=='true' or a['NoDisplay']=='true':continue
                if a['OnlyShowIn'] and not desktop.intersection(a['OnlyShowIn'].split(';')):continue
                if desktop.intersection(a['NotShowIn'].split(';')):continue
                if a['TryExec'] and not shutil.which(a['TryExec']):continue
                entries.append({'kind':'app','id':str(path),'title':a['Name'] or path.stem,'detail':a['Comment'],'icon':a['Icon'],'roles':roles_for(a)})
            except (OSError,configparser.Error,KeyError):continue
    return entries


def resolve_application(value, entries=None):
    if value=="gooba-media" or Path(value).name=="gooba-media.desktop":return [str(Path(__file__).resolve().parents[1]/"bin/gooba-media")]
    if value in ("gooba-files","Gooba Files") or Path(value).name=="gooba-files.desktop":return [str(Path(__file__).resolve().parents[1]/"bin/gooba-files")]
    if value=="gooba-notepad":return [str(Path(__file__).resolve().parents[1]/"bin/islectl"),"panel","notepad"]
    entries=applications() if entries is None else entries
    for entry in entries:
        if value in (entry['id'],Path(entry['id']).name):return ['gio','launch',entry['id']]
    matches=[entry for entry in entries if entry['title'].casefold().split(' (')[0]==value.casefold()]
    if matches:
        return ['gio','launch',matches[0]['id']]
    executable=shutil.which(value)
    if executable:return [executable]
    raise ValueError('Application is unavailable: '+value+'. Choose another in Settings → Default apps.')
