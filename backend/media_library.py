"""Bounded local media queues and private player preferences; no transcoding."""
import json,math,os,re,sys,threading
from pathlib import Path
from urllib.parse import urlsplit,unquote
from core import atomic_json
IMAGE={'.png','.jpg','.jpeg','.webp','.avif','.bmp','.gif','.tif','.tiff','.svg'}
AUDIO={'.mp3','.flac','.wav','.ogg','.opus','.m4a','.aac','.aiff','.wma'}
VIDEO={'.mp4','.mkv','.webm','.mov','.avi','.m4v','.mpeg','.mpg','.ts','.ogv'}
MIMES='video/mp4;video/x-matroska;video/webm;video/quicktime;video/x-msvideo;video/mpeg;audio/mpeg;audio/flac;audio/x-flac;audio/x-wav;audio/ogg;audio/opus;audio/mp4;audio/aac;image/png;image/jpeg;image/webp;image/avif;image/bmp;image/gif;image/tiff;image/svg+xml;'
DEFAULTS={'volume':.7,'muted':False,'rate':1.0,'repeat':'off','shuffle':False,'slideshowSeconds':5,'queueVisible':True}
LIMIT=1000

def local_path(value):
 if not isinstance(value,str) or not value or '\0' in value:raise ValueError('Choose a local media file')
 parsed=urlsplit(value)
 if parsed.scheme:
  if parsed.scheme!='file' or parsed.netloc not in ('','localhost'):raise ValueError('Only local files are supported')
  value=unquote(parsed.path)
 return Path(value).expanduser().resolve()
def kind(path):
 suffix=path.suffix.lower()
 return 'photo' if suffix in IMAGE else 'music' if suffix in AUDIO else 'video' if suffix in VIDEO else ''
def item(value):
 path=local_path(value);category=kind(path)
 if not category or not path.is_file():raise ValueError('Unsupported or missing media file: '+path.name)
 cover=next((p.as_uri() for name in ('cover.jpg','cover.png','folder.jpg','folder.png') if (p:=path.parent/name).is_file()),'') if category=='music' else ''
 return {'uri':path.as_uri(),'name':path.name,'kind':category,'cover':cover}
def natural(value):return [int(s) if s.isdigit() else s.casefold() for s in re.split(r'(\d+)',value)]
def queue(values):
 if not isinstance(values,list) or len(values)>LIMIT:raise ValueError('Open at most 1000 files at once')
 result=[];errors=[];seen=set()
 for value in values:
  try:
   row=item(value)
   if row['uri'] not in seen:result.append(row);seen.add(row['uri'])
  except (OSError,ValueError) as e:errors.append(str(e))
 return result,errors

def folder(value):
 path=local_path(value)
 if not path.is_dir():raise ValueError('Choose a local folder')
 paths=[];limited=False
 # Bound directory work as well as the queue. Never recurse into large libraries.
 with os.scandir(path) as entries:
  for count,entry in enumerate(entries):
   if count>=10000:limited=True;break
   if kind(Path(entry.name)) and entry.is_file():
    paths.append(Path(entry.path))
    if len(paths)>=LIMIT:limited=True;break
 rows,errors=queue([str(p) for p in sorted(paths,key=lambda p:natural(p.name))])
 if limited:errors.append('Folder list limited to 1000 media files / 10000 entries.')
 return rows,errors

def preferences(data):
 if not isinstance(data,dict):raise ValueError('Invalid player preferences')
 out=dict(DEFAULTS)
 for k in DEFAULTS:
  if k in data:out[k]=data[k]
 for k,low,high in [('volume',0,1),('rate',.25,3),('slideshowSeconds',1,60)]:
  if type(out[k]) not in (int,float) or not math.isfinite(out[k]) or not low<=out[k]<=high:raise ValueError('Invalid '+k)
 for k in ('muted','shuffle','queueVisible'):
  if type(out[k]) is not bool:raise ValueError('Invalid '+k)
 if out['repeat'] not in ('off','one','all'):raise ValueError('Invalid repeat mode')
 return out

def desktop_entry(root):
 # Desktop Entry quoting (not shell parsing); % in file paths must be escaped.
 command=str(Path(root)/'bin/gooba-media').replace('\\','\\\\').replace('"','\\"').replace('`','\\`').replace('$','\\$').replace('%','%%')
 return '[Desktop Entry]\nType=Application\nName=Gooba Media\nComment=Videos, music and photos in Gooba Shell\nExec="'+command+'" %U\nIcon=applications-multimedia\nTerminal=false\nCategories=AudioVideo;Player;\nMimeType='+MIMES+'\n'

class Bridge:
 def __init__(self,base):
  self.path=Path(base)/'media.json';self.output=threading.Lock();self.mpris=None
 def emit(self,value):
  with self.output:print(json.dumps(value,ensure_ascii=False),flush=True)
 def handle(self,msg):
  op=msg.get('op')
  if op=='init':
   try:prefs=preferences(json.loads(self.path.read_text()))
   except (OSError,ValueError):prefs=dict(DEFAULTS)
   self.emit({'preferences':prefs})
   try:
    from media_mpris import Mpris
    self.mpris=Mpris(self.emit)
   except Exception as e:self.emit({'mprisUnavailable':str(e)})
   values=json.loads(os.environ.get('GOOBA_MEDIA_FILES','[]'));rows,errors=queue(values)
   if rows or errors:self.emit({'queue':rows,'append':False,'errors':errors})
  elif op in ('open','folder'):
   rows,errors=folder(msg.get('path')) if op=='folder' else queue(msg.get('files',[]))
   self.emit({'queue':rows,'append':bool(msg.get('append')),'errors':errors})
  elif op in ('preferences','close'):
   atomic_json(self.path,preferences(msg.get('value')))
   if op=='close':self.emit({'closed':True})
  elif op=='state' and self.mpris:self.mpris.update(msg.get('value',{}))
  elif op=='seeked' and self.mpris:self.mpris.seeked(int(msg.get('value',0)))
  else:
   if op not in ('state','seeked'):raise ValueError('Unknown media operation')

def main():
 bridge=Bridge(Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'gooba-shell')
 for line in sys.stdin:
  try:
   if len(line)>1024*1024:raise ValueError('Media request too large')
   msg=json.loads(line);bridge.handle(msg)
   if msg.get('op')=='close':break
  except Exception as e:bridge.emit({'error':str(e)})
 if bridge.mpris:bridge.mpris.close()
if __name__=='__main__':main()
