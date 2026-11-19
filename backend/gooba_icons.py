"""Export the shell's original rounded glyphs as a standard icon theme."""
import re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ALIASES={
 'folder':['folder','inode-directory','folder-documents','folder-download','folder-pictures','folder-videos','folder-music','folder-open'],
 'home':['user-home','folder-home'], 'file':['text-x-generic','text-plain','application-x-zerosize','application-pdf'],
 'wallpaper':['image-x-generic','preferences-desktop-wallpaper'], 'windows':['system-file-manager','gooba-files'],
 'terminal':['utilities-terminal'], 'edit':['accessories-text-editor','gooba-notepad'], 'trash':['user-trash','user-trash-full'],
 'media':['audio-x-generic','multimedia-player'], 'play':['video-x-generic','media-playback-start'],
 'settings':['preferences-system','preferences-desktop'], 'network':['network-wireless','network-wireless-connected'],
 'volume':['audio-volume-high','audio-volume-medium','audio-volume-low'], 'battery':['battery','battery-full','battery-good'],
 'search':['system-search','edit-find'], 'isle':['gooba-shell'], 'clock':['preferences-system-time'],
 'copy':['edit-copy'], 'cut':['edit-cut'], 'paste':['edit-paste'], 'close':['window-close'], 'reboot':['view-refresh'],
 'back':['go-previous'], 'forward':['go-next'], 'up':['go-up'], 'lock':['system-lock-screen'],
 'bluetooth':['bluetooth'], 'monitor':['video-display'], 'keyboard':['input-keyboard'], 'mouse':['input-mouse']}

def write_icons(base,palette):
    paths=dict(re.findall(r'\b(\w+):"([^"]+)"',(ROOT/'ui/IsleIcon.qml').read_text()))
    folder=base/'share/icons/Gooba';dest=folder/'scalable/mimetypes';dest.mkdir(parents=True,exist_ok=True)
    index='[Icon Theme]\nName=Gooba Icons\nComment=Original rounded Gooba Shell glyphs\nInherits=Adwaita,hicolor\nDirectories=scalable/mimetypes\n\n[scalable/mimetypes]\nSize=48\nType=Scalable\nMinSize=16\nMaxSize=256\nContext=MimeTypes\n'
    (folder/'index.theme').write_text(index)
    for glyph,path in paths.items():
        color=palette['accent'] if glyph in ('folder','home','isle','windows') else palette['text']
        svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="48" height="48"><path d="{path}" fill="none" stroke="{color}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/></svg>\n'
        for name in [f'gooba-{glyph}']+ALIASES.get(glyph,[]):
            target=dest/(name+'.svg');tmp=target.with_suffix('.tmp');tmp.write_text(svg);tmp.replace(target)
    return folder
