"""Bounded local media queues and private player preferences; safe photo decode fallback."""
import hashlib,json,math,mimetypes,os,re,shutil,subprocess,sys,threading
from pathlib import Path
from urllib.parse import urlsplit,unquote
from core import atomic_json

IMAGE={
 '.png','.jpg','.jpeg','.jpe','.jfif','.pjpeg','.pjp','.webp','.avif','.heic','.heif',
 '.bmp','.dib','.gif','.apng','.tif','.tiff','.svg','.svgz','.ico','.cur','.jxl',
 '.tga','.qoi','.ppm','.pgm','.pbm','.pnm','.dds','.xbm','.xpm','.psd','.pcx','.jp2','.j2k'
}
AUDIO={
 '.mp3','.flac','.wav','.wave','.ogg','.oga','.opus','.m4a','.m4b','.aac','.aiff',
 '.aif','.aifc','.wma','.alac','.ape','.wv','.mka','.amr','.ac3','.dts','.mp2',
 '.mpc','.spx','.mid','.midi','.caf','.au','.snd'
}
VIDEO={
 '.mp4','.mkv','.webm','.mov','.avi','.m4v','.mpeg','.mpg','.mpe','.ts','.m2ts',
 '.mts','.ogv','.flv','.f4v','.wmv','.asf','.3gp','.3g2','.vob','.rm','.rmvb',
 '.divx','.m2v','.mpv','.h264','.hevc','.y4m'
}
MIMES=(
 'video/mp4;video/x-matroska;video/webm;video/quicktime;video/x-msvideo;video/mpeg;'
 'video/mp2t;video/ogg;video/x-flv;video/x-ms-wmv;video/3gpp;video/x-m4v;'
 'audio/mpeg;audio/flac;audio/x-flac;audio/x-wav;audio/wav;audio/ogg;audio/opus;'
 'audio/mp4;audio/aac;audio/x-aiff;audio/x-ms-wma;audio/x-matroska;audio/webm;'
 'image/png;image/jpeg;image/webp;image/avif;image/heic;image/heif;image/bmp;'
 'image/gif;image/tiff;image/svg+xml;image/x-icon;image/vnd.microsoft.icon;image/jxl;image/x-tga;'
)
DEFAULTS={'volume':.7,'muted':False,'rate':1.0,'repeat':'off','shuffle':False,'slideshowSeconds':5,'queueVisible':True}
LIMIT=1000
_QT_DIRECT_IMAGE_EXTS={'.png','.jpg','.jpeg','.jpe','.jfif','.webp','.bmp','.gif','.svg','.ico','.ppm','.pgm','.pbm','.xbm','.xpm'}

def _sniff_header(path):
 try:
  with open(path,'rb') as f:
   head=f.read(32)
 except OSError:
  return ''
 if head.startswith(b'\x89PNG\r\n\x1a\n'):return 'png'
 if head.startswith(b'\xff\xd8\xff'):return 'jpeg'
 if head[:4]==b'RIFF' and head[8:12]==b'WEBP':return 'webp'
 if head.startswith((b'GIF87a',b'GIF89a')):return 'gif'
 if head.startswith(b'BM'):return 'bmp'
 if head[:4] in (b'II*\x00',b'MM\x00*'):return 'tiff'
 if head[4:8]==b'ftyp' and any(b in head[8:20] for b in (b'avif',b'avis',b'heic',b'heix',b'mif1',b'msf1')):return 'heif'
 if head.startswith((b'\xff\x0a',b'\x00\x00\x00\x0cJXL ')):return 'jxl'
 if head.startswith(b'qoif'):return 'qoi'
 if head.startswith(b'8BPS'):return 'psd'
 if head.startswith(b'DDS '):return 'dds'
 if head.startswith((b'ID3',b'\xff\xfb',b'\xff\xf3',b'\xff\xf2')):return 'audio'
 if head.startswith(b'fLaC'):return 'audio'
 if head[:4]==b'RIFF' and head[8:12]==b'WAVE':return 'audio'
 if head.startswith(b'OggS'):return 'audio'
 if head.startswith(b'\x1a\x45\xdf\xa3'):return 'video'
 if head[4:8]==b'ftyp':return 'video'
 if head[:4]==b'RIFF' and head[8:12]==b'AVI ':return 'video'
 return ''

def local_path(value):
 if not isinstance(value,str) or not value or '\0' in value:raise ValueError('Choose a local media file')
 if value.startswith('file://'):
  parsed=urlsplit(value)
  if parsed.netloc not in ('','localhost'):raise ValueError('Only local files are supported')
  raw_path=parsed.path+('#'+parsed.fragment if parsed.fragment else '')
  value=unquote(raw_path)
 elif '://' in value:
  parsed=urlsplit(value)
  if parsed.scheme!='file' or parsed.netloc not in ('','localhost'):raise ValueError('Only local files are supported')
  value=unquote(parsed.path)
 return Path(value).expanduser().resolve()

def kind(path):
 suffix=path.suffix.lower()
 if suffix in IMAGE:return 'photo'
 if suffix in AUDIO:return 'music'
 if suffix in VIDEO:return 'video'
 mime,_=mimetypes.guess_type(str(path))
 if mime:
  if mime.startswith('image/'):return 'photo'
  if mime.startswith('audio/'):return 'music'
  if mime.startswith('video/'):return 'video'
 if path.is_file():
  sig=_sniff_header(path)
  if sig in ('png','jpeg','webp','gif','bmp','tiff','heif','jxl','qoi','psd','dds'):return 'photo'
  if sig=='audio':return 'music'
  if sig=='video':return 'video'
 return ''

def decode_photo_fallback(path):
 """Convert exotic or extension-mismatched images to a cached PNG so Qt Image always displays them."""
 path=Path(path)
 runtime=Path(os.environ.get('XDG_RUNTIME_DIR',f'/tmp/gooba-media-{os.getuid()}'))/'gooba-media-cache'
 runtime.mkdir(parents=True,exist_ok=True)
 st=path.stat()
 key=hashlib.sha1(f'{path}:{st.st_mtime_ns}:{st.st_size}'.encode()).hexdigest()[:20]
 dest=runtime/f'{key}.png'
 if dest.is_file():return dest.as_uri()
 tmp=dest.with_suffix('.tmp.png')
 try:
  from PIL import Image,ImageOps
  with Image.open(path) as im:
   im=ImageOps.exif_transpose(im)
   if im.mode not in ('RGB','RGBA'):im=im.convert('RGBA')
   im.save(tmp,format='PNG')
  tmp.replace(dest)
  return dest.as_uri()
 except Exception:
  if tmp.exists():tmp.unlink(missing_ok=True)
 if shutil.which('ffmpeg'):
  res=subprocess.run(['ffmpeg','-v','error','-y','-i',str(path),'-frames:v','1',str(tmp)],capture_output=True,timeout=10)
  if res.returncode==0 and tmp.is_file():
   tmp.replace(dest)
   return dest.as_uri()
  if tmp.exists():tmp.unlink(missing_ok=True)
 return ''

def _needs_eager_decode(path):
 suffix=path.suffix.lower()
 sig=_sniff_header(path)
 # Mismatched extension vs actual bytes (e.g. WEBP/JPEG saved with .png extension) trips QImageReader
 if suffix=='.png' and sig and sig!='png':return True
 if suffix in ('.jpg','.jpeg','.jpe','.jfif') and sig and sig!='jpeg':return True
 if suffix=='.webp' and sig and sig!='webp':return True
 if suffix not in _QT_DIRECT_IMAGE_EXTS:return True
 return False

def item(value):
 path=local_path(value);category=kind(path)
 if not category or not path.is_file():raise ValueError('Unsupported or missing media file: '+path.name)
 cover=next((p.as_uri() for name in ('cover.jpg','cover.png','folder.jpg','folder.png') if (p:=path.parent/name).is_file()),'') if category=='music' else ''
 display_uri=path.as_uri()
 decoded=False
 if category=='photo' and _needs_eager_decode(path):
  fb=decode_photo_fallback(path)
  if fb:display_uri=fb;decoded=True
 return {'uri':display_uri,'sourceUri':path.as_uri(),'name':path.name,'kind':category,'cover':cover,'decoded':decoded}

def natural(value):return [int(s) if s.isdigit() else s.casefold() for s in re.split(r'(\d+)',value)]

def queue(values):
 if not isinstance(values,list) or len(values)>LIMIT:raise ValueError('Open at most 1000 files at once')
 result=[];errors=[];seen=set()
 for value in values:
  try:
   row=item(value)
   key=row.get('sourceUri',row['uri'])
   if key not in seen:result.append(row);seen.add(key)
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
   if entry.is_file() and kind(Path(entry.path)):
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
  elif op=='decode-photo':
   p=local_path(msg.get('uri',''))
   fb=decode_photo_fallback(p) if p.is_file() else ''
   self.emit({'decodedPhoto':{'sourceUri':p.as_uri(),'uri':fb}})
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
