#!/usr/bin/env python3
"""Gooba Files: GIO-backed browsing and cancellable, non-overwriting operations."""
import fcntl
import concurrent.futures, hashlib, json, mimetypes, os, stat, subprocess, sys, threading, time, zipfile, tarfile
from pathlib import Path
import gi
gi.require_version('Gio','2.0')
from gi.repository import Gio, GLib
from core import atomic_json
BASE=Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'gooba-shell'
ATTR='standard::*,time::modified,unix::mode,access::*,trash::orig-path'
PROP_ATTR='standard::*,time::modified,time::created,time::access,unix::mode,unix::uid,unix::gid,owner::user,owner::group,access::*,trash::orig-path'
VIRTUAL_FS={'proc','sysfs','devtmpfs','tmpfs','devpts','cgroup','cgroup2','pstore','efivarfs','bpf','tracefs','debugfs','securityfs','configfs','fusectl','hugetlbfs','mqueue','ramfs','autofs','overlay','squashfs','nsfs','rpc_pipefs','binfmt_misc','fuse.portal','fuse.gvfsd-fuse','fuse.xdg-document-portal'}

def _unescape_mount(value):
    return value.replace('\\040',' ').replace('\\011','\t').replace('\\012','\n').replace('\\134','\\')

def _block_parent(device):
    name=Path(device).name
    if name.startswith(('nvme','mmcblk')) and 'p' in name:
        return name.rsplit('p',1)[0]
    return name.rstrip('0123456789') or name

def _same_disk_devs(path,mounts_path=Path('/proc/mounts')):
    root_dev=os.lstat(path).st_dev
    devs={root_dev}
    try:
        real=os.path.realpath(path)
        entries=[]
        for line in Path(mounts_path).read_text().splitlines():
            parts=line.split()
            if len(parts)<3:continue
            dev,mp,fs=_unescape_mount(parts[0]),_unescape_mount(parts[1]),parts[2]
            if fs in VIRTUAL_FS or not dev.startswith('/dev/'):continue
            entries.append((dev,mp))
        best_dev='';best_len=-1
        for dev,mp in entries:
            if real==mp or (mp=='/' and real.startswith('/')) or real.startswith(mp.rstrip('/')+'/'):
                if len(mp)>best_len:best_len=len(mp);best_dev=dev
        if best_dev:
            for dev,mp in entries:
                if dev==best_dev:
                    try:devs.add(os.lstat(mp).st_dev)
                    except OSError:pass
    except OSError:pass
    return devs
def _device_label(device,mountpoint,sys_block=Path('/sys/block')):
    by_label=Path('/dev/disk/by-label')
    if device.startswith('/dev/') and by_label.is_dir():
        try:
            target=os.path.realpath(device)
            for entry in by_label.iterdir():
                if os.path.realpath(entry)==target:
                    return entry.name.replace('\\x20',' ')
        except OSError:pass
    if mountpoint=='/':
        try:
            model=(sys_block/_block_parent(device)/'device/model').read_text().strip()
            if model:return model
        except OSError:pass
        return 'System (/)'
    return Path(mountpoint).name or mountpoint

def file_extension(target):
    name=target.get_basename() or ''
    if not name or (name.startswith('.') and name.count('.')==1):return ''
    return Path(name).suffix.lower()

def file(value):
    if not isinstance(value,str) or not value or '\0' in value:raise ValueError('Enter a valid location')
    return Gio.File.new_for_uri(value) if '://' in value else Gio.File.new_for_path(os.path.abspath(os.path.expanduser(value)))
def named(parent,name):
    if not isinstance(name,str) or name in ('','.','..') or '/' in name or '\0' in name:raise ValueError('Enter a name without slashes')
    return parent.get_child(name)
def info_row(f,i):
    icon=i.get_icon();names=icon.get_names() if isinstance(icon,Gio.ThemedIcon) else []
    return dict(uri=f.get_uri(),path=f.get_path() or '',name=i.get_display_name(),directory=i.get_file_type()==Gio.FileType.DIRECTORY,symlink=i.get_is_symlink(),size=i.get_size(),modified=i.get_attribute_uint64('time::modified'),mime=i.get_content_type() or 'application/octet-stream',icon=next(iter(names),'text-x-generic'),hidden=i.get_is_hidden(),mode=i.get_attribute_uint32('unix::mode'),original=i.get_attribute_byte_string('trash::orig-path') or '')

class Files:
    def __init__(self,base=BASE,emit=None):
        self.base=Path(base);self.base.mkdir(parents=True,exist_ok=True);self.emit=emit or (lambda data:None)
        self.prefs=self.base/'files.json';self.cancel={};self.lock=threading.Lock()
    def preferences(self):
        try:return json.loads(self.prefs.read_text())
        except (OSError,ValueError):return {'bookmarks':[],'view':'grid','hidden':False,'sort':'name','descending':False}
    def update_preferences(self,change):
        # File-manager windows have separate bridges; serialize read/modify/write.
        with self.lock, (self.base/'files.lock').open('a') as guard:
            fcntl.flock(guard,fcntl.LOCK_EX)
            value=self.preferences();change(value);atomic_json(self.prefs,value)
            return value
    def save(self,msg):
        return self.update_preferences(lambda value:value.update({key:msg[key] for key in ('bookmarks','view','hidden','sort','descending') if key in msg}))
    def open_file(self,uri,application=None,remember=True):
        target=file(uri)
        content=target.query_info('standard::content-type,standard::type',Gio.FileQueryInfoFlags.NONE,None)
        mime=content.get_content_type() or 'application/octet-stream'
        ext=file_extension(target) if content.get_file_type()!=Gio.FileType.DIRECTORY else ''
        should_remember=application is not None and bool(remember)
        prefs=self.preferences()
        chosen=application or (prefs.get('fileExtensions',{}).get(ext) if ext else None) or prefs.get('fileApps',{}).get(mime)
        def persist_choice(app_id):
            def apply(value):
                if ext:value.setdefault('fileExtensions',{})[ext]=app_id
                value.setdefault('fileApps',{})[mime]=app_id
            self.update_preferences(apply)
        def forget_stale():
            def apply(value):
                if ext and value.get('fileExtensions',{}).get(ext)==chosen:value['fileExtensions'].pop(ext,None)
                if value.get('fileApps',{}).get(mime)==chosen:value['fileApps'].pop(mime,None)
            self.update_preferences(apply)
        if chosen=='gooba-media.desktop':
            from media_library import item
            item(target.get_uri())
            subprocess.Popen([str(Path(__file__).resolve().parents[1]/'bin/gooba-media'),target.get_uri()],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
            if should_remember:
                persist_choice(chosen)
                self.emit({'notice':'Remembered Gooba Media for '+(ext+' files' if ext else mime+' files')+' in Gooba Files.'})
            return
        app=Gio.DesktopAppInfo.new(chosen) if chosen else None
        if chosen and not app:
            if application is not None:raise ValueError('Application unavailable')
            forget_stale()
            self.emit({'notice':'The remembered app is no longer installed; using the system default.'})
        if app:
            if not app.launch([target],None):raise ValueError('The application could not open this file')
            if should_remember and content.get_file_type()!=Gio.FileType.DIRECTORY:
                persist_choice(chosen)
                self.emit({'notice':'Remembered '+app.get_display_name()+' for '+(ext+' files' if ext else mime+' files')+' in Gooba Files.'})
        elif not Gio.AppInfo.launch_default_for_uri(target.get_uri(),None):
            raise ValueError('No application could open this file; choose Open with…')
    def _trash_files_dir(self):
        data_home=Path(os.environ.get('XDG_DATA_HOME') or (Path.home()/'.local/share'))
        return data_home/'Trash/files'
    def places(self):
        home=Path.home();places=[{'name':'Home','uri':home.as_uri(),'icon':'user-home'}]
        for label,xdg_key in (('Desktop','DESKTOP'),('Documents','DOCUMENTS'),('Downloads','DOWNLOAD'),('Pictures','PICTURES'),('Music','MUSIC'),('Videos','VIDEOS')):
            try:
                result=subprocess.run(['xdg-user-dir',xdg_key],capture_output=True,text=True,timeout=2)
                p=Path(result.stdout.strip()) if result.returncode==0 and result.stdout.strip() else home/label
            except (OSError,subprocess.TimeoutExpired):p=home/label
            if p==home and (home/label).is_dir():p=home/label
            if p.is_dir() and p!=home:places.append({'name':label,'uri':p.as_uri(),'icon':'folder-'+label.lower()})
        places.extend([{'name':'File system','uri':'file:///','icon':'drive-harddisk'},{'name':'Trash','uri':'trash:///','icon':'user-trash'}])
        monitor=Gio.VolumeMonitor.get()
        for mount in monitor.get_mounts():places.append({'name':mount.get_name(),'uri':mount.get_root().get_uri(),'icon':'drive-removable-media','mounted':True})
        return places
    def disks(self,mounts_path=Path('/proc/mounts'),sys_block=Path('/sys/block')):
        by_device={};rows=[]
        try:lines=Path(mounts_path).read_text().splitlines()
        except OSError:lines=[]
        for line in lines:
            parts=line.split()
            if len(parts)<3:continue
            device,mountpoint,fstype=_unescape_mount(parts[0]),_unescape_mount(parts[1]),parts[2]
            if fstype in VIRTUAL_FS or 'AppImage' in fstype or 'AppImage' in device:continue
            if mountpoint.startswith(('/proc','/sys','/dev','/boot','/snap','/tmp/.mount_','/run/credentials')):continue
            if not device.startswith('/dev/') and not fstype.startswith(('nfs','cifs','smb','sshfs','fuse.sshfs','fuse.rclone')):continue
            prev=by_device.get(device)
            if prev is not None:
                if prev[0]=='/' or (mountpoint!='/' and len(mountpoint)>=len(prev[0])):continue
            by_device[device]=(mountpoint,fstype)
        seen_mounts=set()
        for device,(mountpoint,fstype) in by_device.items():
            try:st=os.statvfs(mountpoint)
            except OSError:continue
            total=st.f_blocks*st.f_frsize
            if total<=0:continue
            free=st.f_bavail*st.f_frsize
            used=max(0,total-free)
            removable=False
            if device.startswith('/dev/'):
                try:removable=(Path(sys_block)/_block_parent(device)/'removable').read_text().strip()=='1'
                except OSError:pass
            seen_mounts.add(mountpoint)
            rows.append({'name':_device_label(device,mountpoint,Path(sys_block)),'device':device,'mountpoint':mountpoint,'uri':Path(mountpoint).as_uri(),'fstype':fstype,'total':total,'used':used,'free':free,'percent':round(used/total*100,1),'removable':removable,'mounted':True})
        try:
            for mount in Gio.VolumeMonitor.get().get_mounts():
                root=mount.get_root();path=root.get_path() or ''
                if path and path in seen_mounts:continue
                total=free=0
                try:
                    fi=root.query_filesystem_info('filesystem::size,filesystem::free',None)
                    total=fi.get_attribute_uint64('filesystem::size');free=fi.get_attribute_uint64('filesystem::free')
                except GLib.Error:pass
                if total<=0:continue
                used=max(0,total-free)
                rows.append({'name':mount.get_name(),'device':'','mountpoint':path or root.get_uri(),'uri':root.get_uri(),'fstype':'mount','total':total,'used':used,'free':free,'percent':round(used/total*100,1),'removable':True,'mounted':True})
        except Exception:pass
        rows.sort(key=lambda r:(r['mountpoint']!='/' ,r['name'].casefold()))
        return rows
    def properties(self,uri):
        if uri.rstrip('/')=='trash:':
            trash_dir=self._trash_files_dir()
            vol=None
            stat_target=trash_dir if trash_dir.exists() else Path.home()
            try:
                st=os.statvfs(stat_target);total=st.f_blocks*st.f_frsize
                if total>0:
                    free=st.f_bavail*st.f_frsize;used=max(0,total-free)
                    vol={'total':total,'used':used,'free':free,'percent':round(used/total*100,1)}
            except OSError:pass
            mtime=0
            try:mtime=int(trash_dir.stat().st_mtime) if trash_dir.exists() else 0
            except OSError:pass
            return {
                'uri':'trash:///','path':str(trash_dir),'name':'Trash','directory':True,'symlink':False,
                'size':0,'modified':mtime,'created':0,'accessed':0,'mime':'inode/directory',
                'mimeDescription':'Trash','icon':'user-trash','hidden':False,'mode':0o40700,
                'modeText':'drwx------','modeOctal':'0700','owner':'','group':'',
                'symlinkTarget':'','readable':True,'writable':True,'executable':True,
                'original':'','volume':vol,
            }
        f=file(uri);i=f.query_info(PROP_ATTR,Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,None)
        row=info_row(f,i);path=f.get_path() or ''
        if row['symlink'] and path:row['directory']=os.path.isdir(path)
        row['mimeDescription']=Gio.content_type_get_description(row['mime']) or row['mime']
        row['created']=i.get_attribute_uint64('time::created')
        row['accessed']=i.get_attribute_uint64('time::access')
        row['owner']=i.get_attribute_string('owner::user') or str(i.get_attribute_uint32('unix::uid'))
        row['group']=i.get_attribute_string('owner::group') or str(i.get_attribute_uint32('unix::gid'))
        mode=row.get('mode') or 0
        row['modeText']=stat.filemode(mode) if mode else ''
        row['modeOctal']=format(mode&0o7777,'04o') if mode else ''
        row['symlinkTarget']=i.get_symlink_target() or '' if row['symlink'] else ''
        row['readable']=bool(i.get_attribute_boolean('access::can-read'))
        row['writable']=bool(i.get_attribute_boolean('access::can-write'))
        row['executable']=bool(i.get_attribute_boolean('access::can-execute'))
        vol=None
        if path:
            try:
                st=os.statvfs(path);total=st.f_blocks*st.f_frsize
                if total>0:
                    free=st.f_bavail*st.f_frsize;used=max(0,total-free)
                    vol={'total':total,'used':used,'free':free,'percent':round(used/total*100,1)}
            except OSError:pass
        if vol is None:
            try:
                fi=f.query_filesystem_info('filesystem::size,filesystem::free',None)
                total=fi.get_attribute_uint64('filesystem::size');free=fi.get_attribute_uint64('filesystem::free')
                if total>0:
                    used=max(0,total-free)
                    vol={'total':total,'used':used,'free':free,'percent':round(used/total*100,1)}
            except GLib.Error:pass
        row['volume']=vol
        return row
    def folder_usage(self,uri,cancel=None,report=None,limit=12):
        is_trash=uri.rstrip('/')=='trash:'
        if is_trash:
            trash_dir=self._trash_files_dir()
            if not trash_dir.is_dir():
                empty={'uri':'trash:///','path':str(trash_dir),'size':0,'files':0,'folders':0,'skipped':0,'top':[],'scanning':False,'cancelled':False}
                if report:report(empty)
                return empty
            f=file('trash:///');path=str(trash_dir)
        else:
            f=file(uri);path=f.get_path()
            if not path or not os.path.isdir(path):raise ValueError('Space analysis requires a local folder')
        allowed_devs=_same_disk_devs(path)
        total_size=0;file_count=0;folder_count=0;skipped=0;seen_inodes=set()
        direct={};stack=[];last_emit=time.monotonic()
        def build(scanning):
            top=sorted(direct.values(),key=lambda r:r['size'],reverse=True)[:limit]
            base=total_size or 1
            items=[dict(r,share=round(r['size']/base*100,1)) for r in top]
            return {'uri':f.get_uri(),'path':path,'size':total_size,'files':file_count,'folders':folder_count,'skipped':skipped,'top':items,'scanning':scanning,'cancelled':bool(cancel and cancel.is_set())}
        try:
            with os.scandir(path) as it:
                for entry in it:
                    if cancel and cancel.is_set():
                        result=build(False)
                        if report:report(result)
                        return result
                    try:
                        st=entry.stat(follow_symlinks=False)
                        if st.st_dev not in allowed_devs:continue
                        is_dir=stat.S_ISDIR(st.st_mode)
                        is_link=stat.S_ISLNK(st.st_mode)
                        child_key=entry.path
                        size=0 if (is_dir or is_link) else st.st_size
                        if not is_dir and not is_link and st.st_nlink>1:
                            ino=(st.st_dev,st.st_ino)
                            if ino in seen_inodes:size=0
                            else:seen_inodes.add(ino)
                        direct[child_key]={'name':entry.name,'path':entry.path,'uri':Path(entry.path).as_uri(),'directory':is_dir,'size':size}
                        if is_dir and not is_link:
                            folder_count+=1;stack.append((entry.path,child_key))
                        else:
                            file_count+=1;total_size+=size
                    except OSError:skipped+=1
        except OSError:skipped+=1
        if report:report(build(True))
        while stack:
            if cancel and cancel.is_set():
                result=build(False)
                if report:report(result)
                return result
            current,bucket=stack.pop()
            try:
                with os.scandir(current) as it:
                    for entry in it:
                        if cancel and cancel.is_set():
                            result=build(False)
                            if report:report(result)
                            return result
                        try:
                            st=entry.stat(follow_symlinks=False)
                            if st.st_dev not in allowed_devs:continue
                            if stat.S_ISLNK(st.st_mode):
                                file_count+=1;continue
                            if stat.S_ISDIR(st.st_mode):
                                folder_count+=1;stack.append((entry.path,bucket))
                            else:
                                file_count+=1
                                size=st.st_size
                                if st.st_nlink>1:
                                    ino=(st.st_dev,st.st_ino)
                                    if ino in seen_inodes:size=0
                                    else:seen_inodes.add(ino)
                                total_size+=size;direct[bucket]['size']+=size
                        except OSError:skipped+=1
            except OSError:skipped+=1
            now=time.monotonic()
            if report and now-last_emit>=0.2:
                last_emit=now;report(build(True))
        result=build(False)
        if report:report(result)
        return result
    def list(self,msg):
        location=file(msg['uri']);rows=[];query=msg.get('query','').casefold();hidden=msg.get('hidden',False)
        # Search current directory and descendants without following links. Stop at a
        # generous, explicit result/work cap; partial results are identified in UI.
        pending=[location];visited=0;limited=False;skipped=0;deadline=time.monotonic()+12
        while pending:
            parent=pending.pop()
            try:enum=parent.enumerate_children(ATTR,Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,None)
            except GLib.Error:
                if parent.equal(location):raise
                skipped+=1;continue
            try:
                while True:
                    i=enum.next_file(None)
                    if i is None:break
                    visited+=1;child=parent.get_child(i.get_name())
                    if not hidden and i.get_is_hidden():continue
                    row=info_row(child,i)
                    # Directory symlinks navigate normally but are never recursed in search.
                    if row['symlink'] and child.get_path():row['directory']=os.path.isdir(child.get_path())
                    if not query or query in row['name'].casefold():rows.append(row)
                    if query and row['directory'] and not row['symlink']:pending.append(child)
                    if visited>=50000 or len(rows)>=10000 or time.monotonic()>deadline:limited=True;break
            finally:enum.close(None)
            if limited or not query:break
        key=msg.get('sort','name');descending=bool(msg.get('descending'))
        rows.sort(key=lambda r:(r.get(key, r['name']).casefold() if isinstance(r.get(key,r['name']),str) else r.get(key,0)),reverse=descending)
        rows.sort(key=lambda r:not r['directory'])
        parent=location.get_parent();free=None
        try:free=location.query_filesystem_info('filesystem::free',None).get_attribute_uint64('filesystem::free')
        except GLib.Error:pass
        signature=hashlib.sha256(json.dumps(rows,ensure_ascii=False,separators=(',',':')).encode()).hexdigest()
        result=dict(uri=location.get_uri(),path=location.get_path() or location.get_uri(),parent=parent.get_uri() if parent else '',signature=signature,limited=limited,skipped=skipped,free=free)
        if msg.get('signature')==signature:result['unchanged']=True
        else:result['entries']=rows
        return result
    def preview(self,uri):
        f=file(uri);i=f.query_info(ATTR,Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,None);row=info_row(f,i);path=f.get_path()
        row['text']='';row['image']=''
        if path and not row['directory'] and not row['symlink']:
            if row['mime'].startswith('image/'):
                from PIL import Image,ImageOps
                cache=self.base/'cache/files';cache.mkdir(parents=True,exist_ok=True)
                key=hashlib.sha256((uri+str(row['modified'])+str(row['size'])).encode()).hexdigest();thumb=cache/(key+'.png')
                if not thumb.exists():
                    with Image.open(path) as im:
                        im=ImageOps.exif_transpose(im);im.thumbnail((900,900));im.convert('RGBA').save(thumb)
                    # Keep previews bounded on disk.
                    old=sorted(cache.glob('*.png'),key=lambda p:p.stat().st_mtime)
                    for stale in old[:-128]:stale.unlink(missing_ok=True)
                row['image']=thumb.as_uri()
            elif row['mime'].startswith('text/') or row['mime'] in ('application/json','application/xml','application/javascript','application/x-shellscript'):
                with open(path,'rb') as stream:row['text']=stream.read(32768).decode('utf8',errors='replace')
        return row
    def copy_tree(self,source,target,cancel,progress,move=False):
        # GIO never overwrites without OVERWRITE. Preflight ancestor check prevents
        # recursive copies into themselves, including paths through directory links.
        if target.query_exists(cancel):raise ValueError('Name already exists: '+target.get_parse_name())
        sp,tp=source.get_path(),target.get_path()
        if sp and tp and (Path(tp).resolve()==Path(sp).resolve() or Path(sp).resolve() in Path(tp).resolve().parents):raise ValueError('Cannot put a folder inside itself')
        flags=Gio.FileCopyFlags.NOFOLLOW_SYMLINKS
        if move:
            try:source.move(target,flags,cancel,progress,None);return
            except GLib.Error as e:
                if not e.matches(Gio.io_error_quark(),Gio.IOErrorEnum.WOULD_RECURSE):raise
                # Cross-filesystem folder moves: move children individually, remove
                # only the now-empty source. Cancellation never discards remaining data.
                target.make_directory(cancel)
                enum=source.enumerate_children('standard::name',Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,cancel)
                try:
                    while True:
                        child=enum.next_file(cancel)
                        if child is None:break
                        self.copy_tree(source.get_child(child.get_name()),target.get_child(child.get_name()),cancel,progress,True)
                finally:enum.close(None)
                source.delete(cancel);return
        kind=source.query_file_type(Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,cancel)
        if kind==Gio.FileType.DIRECTORY:
            target.make_directory(cancel)
            enum=source.enumerate_children('standard::name',Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,cancel)
            try:
                while True:
                    child=enum.next_file(cancel)
                    if child is None:break
                    self.copy_tree(source.get_child(child.get_name()),target.get_child(child.get_name()),cancel,progress)
            finally:enum.close(None)
        else:source.copy(target,flags,cancel,progress,None)
    def operation(self,msg,cancel=None):
        cancel=cancel or Gio.Cancellable();action=msg['action'];sources=msg.get('sources',[]);completed=[]
        def progress(current,total,*args):
            now=time.monotonic()
            if now-progress.last>.12:
                progress.last=now;self.emit({'job':{'id':msg.get('id'),'action':action,'current':current,'total':total,'finished':False}})
        progress.last=0
        if action in ('compress','extract'):return self.archive(msg,cancel,progress)
        if action=='empty-trash':
            return self.empty_trash(cancel,progress,root_uri=msg.get('destination') or 'trash:///')
        if action in ('mkdir','new-file'):
            target=named(file(msg['destination']),msg['name'])
            if action=='mkdir':target.make_directory(cancel)
            else:target.create(Gio.FileCreateFlags.NONE,cancel).close(cancel)
            return [target.get_uri()]
        for uri in sources:
            if cancel.is_cancelled():raise ValueError('Cancelled. Completed files and any partial destination were retained.')
            source=file(uri)
            try:
                if action=='trash':source.trash(cancel)
                elif action=='rename':
                    target=named(source.get_parent(),msg['name']);self.copy_tree(source,target,cancel,progress,True)
                elif action in ('copy','move'):
                    target=named(file(msg['destination']),source.get_basename());self.copy_tree(source,target,cancel,progress,action=='move')
                elif action=='restore':
                    i=source.query_info('trash::orig-path',Gio.FileQueryInfoFlags.NONE,cancel);original=i.get_attribute_byte_string('trash::orig-path')
                    if not original:raise ValueError('Original location is unavailable')
                    self.copy_tree(source,file(original),cancel,progress,True)
                else:raise ValueError('Unsupported operation')
                completed.append(uri)
            except Exception as e:raise ValueError(f'{e}\nCompleted {len(completed)} of {len(sources)} items. Existing files were not replaced; partial destinations, if any, were retained.') from e
        return completed
    def _delete_tree(self,target,cancel):
        try:target.delete(cancel);return
        except GLib.Error as e:
            if not e.matches(Gio.io_error_quark(),Gio.IOErrorEnum.NOT_EMPTY):raise
        enum=target.enumerate_children('standard::name',Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,cancel)
        try:
            while True:
                child=enum.next_file(cancel)
                if child is None:break
                self._delete_tree(target.get_child(child.get_name()),cancel)
        finally:enum.close(None)
        target.delete(cancel)
    def empty_trash(self,cancel=None,progress=None,root_uri='trash:///'):
        cancel=cancel or Gio.Cancellable()
        trash=file(root_uri)
        enum=trash.enumerate_children('standard::name',Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS,cancel)
        children=[]
        try:
            while True:
                child=enum.next_file(cancel)
                if child is None:break
                children.append(trash.get_child(child.get_name()))
        finally:enum.close(None)
        deleted=[]
        total=len(children)
        for idx,item in enumerate(children,1):
            if cancel.is_cancelled():raise ValueError('Cancelled emptying Trash.')
            self._delete_tree(item,cancel)
            deleted.append(item.get_uri())
            if progress:progress(idx,total)
        return deleted
    def archive(self,msg,cancel,progress):
        sources=[file(u).get_path() for u in msg.get('sources',[])]
        destination=file(msg['destination']).get_path()
        if not destination or not sources or not all(sources):raise ValueError('Archives require local or mounted paths')
        target=Path(named(file(destination),msg['name']).get_path())
        if target.exists() or target.is_symlink():raise ValueError('Name already exists: '+target.name)
        if msg['action']=='compress':
            for source in sources:
                if Path(source).resolve() in target.resolve().parents:raise ValueError('Save the archive outside the selected folders')
            # Exclusive creation; a partial archive is retained on cancellation.
            with zipfile.ZipFile(target,'x',zipfile.ZIP_DEFLATED) as archive:
                count=0
                for source in sources:
                    source=Path(source)
                    pending=[source]
                    while pending:
                        path=pending.pop()
                        if cancel.is_cancelled():raise ValueError('Cancelled; partial archive retained')
                        if path.is_symlink():raise ValueError('ZIP creation does not follow symbolic links; partial archive retained')
                        relative=str(path.relative_to(source.parent))
                        if path.is_dir():archive.write(path,relative+'/');pending.extend(path.iterdir())
                        else:
                            with path.open('rb') as src,archive.open(relative,'w',force_zip64=True) as dst:
                                while chunk:=src.read(1024*1024):
                                    if cancel.is_cancelled():raise ValueError('Cancelled; partial archive retained')
                                    dst.write(chunk)
                        count+=1;progress(count,0)
            return [str(target)]
        if len(sources)!=1:raise ValueError('Extract one archive at a time')
        target.mkdir() # Always a new directory; never merge extraction with user data.
        def checked(name,size):
            out=(target/name).resolve()
            if out==target.resolve() or target.resolve() not in out.parents:raise ValueError('Unsafe path in archive')
            if cancel.is_cancelled():raise ValueError('Cancelled; partial extraction retained')
            return out
        total=0;count=0
        if zipfile.is_zipfile(sources[0]):
            with zipfile.ZipFile(sources[0]) as archive:
                members=archive.infolist()
                if len(members)>100000 or sum(m.file_size for m in members)>10*1024**3:raise ValueError('Archive exceeds the 10 GiB / 100,000 entry extraction limit')
                for member in members:
                    out=checked(member.filename,member.file_size)
                    if stat.S_ISLNK(member.external_attr>>16):raise ValueError('Archive links are not extracted')
                    if member.is_dir():out.mkdir(parents=True,exist_ok=True);continue
                    out.parent.mkdir(parents=True,exist_ok=True)
                    with archive.open(member) as src,out.open('xb') as dst:
                        while chunk:=src.read(1024*1024):
                            if cancel.is_cancelled():raise ValueError('Cancelled; partial extraction retained')
                            dst.write(chunk)
                    count+=1;progress(count,len(members))
        else:
            with tarfile.open(sources[0]) as archive:
                for member in archive:
                    count+=1;total+=member.size
                    if count>100000 or total>10*1024**3:raise ValueError('Archive exceeds the 10 GiB / 100,000 entry extraction limit')
                    if member.name.rstrip('/') in ('.',''):continue
                    out=checked(member.name,member.size)
                    if member.isdir():out.mkdir(parents=True,exist_ok=True);continue
                    if not member.isfile():raise ValueError('Archive links and special files are not extracted')
                    out.parent.mkdir(parents=True,exist_ok=True)
                    with archive.extractfile(member) as src,out.open('xb') as dst:
                        while chunk:=src.read(1024*1024):
                            if cancel.is_cancelled():raise ValueError('Cancelled; partial extraction retained')
                            dst.write(chunk)
                    progress(count,0)
        return [str(target)]
    def clipboard(self,msg):
        uris=msg.get('sources',[])
        # Standard GNOME/KDE-compatible cut/copy payload; filenames remain URI escaped.
        payload=('cut' if msg.get('cut') else 'copy')+'\n'+'\n'.join(uris)
        subprocess.run(['wl-copy','--type','x-special/gnome-copied-files'],input=payload.encode(),check=True,timeout=5)
    def copy_name(self,sources):
        names=[]
        for u in (sources or []):
            p=file(u).get_path()
            if p: names.append(Path(p).name or p)
            else:
                from urllib.parse import unquote,urlsplit
                names.append(Path(unquote(urlsplit(u).path).rstrip('/')).name or u)
        if not names: raise ValueError('Select a file or folder first')
        text='\n'.join(names)
        subprocess.run(['wl-copy','--type','text/plain;charset=utf-8'],input=text.encode('utf-8'),check=True,timeout=5)
        return len(names)
    def copy_path(self,sources):
        paths=[]
        for u in (sources or []):
            p=file(u).get_path()
            paths.append(p if p else str(u))
        if not paths: raise ValueError('Select a file or folder first')
        text='\n'.join(paths)
        subprocess.run(['wl-copy','--type','text/plain;charset=utf-8'],input=text.encode('utf-8'),check=True,timeout=5)
        return len(paths)
    def copy_image(self,uri):
        p=file(uri).get_path()
        if not p or not os.path.isfile(p): raise ValueError('Choose a local image file')
        raw=Path(p).read_bytes()
        png_bytes=None
        if raw.startswith(b'\x89PNG\r\n\x1a\n'):
            png_bytes=raw
        else:
            try:
                import io
                from PIL import Image,ImageOps
                with Image.open(io.BytesIO(raw)) as im:
                    im=ImageOps.exif_transpose(im)
                    if im.mode not in ('RGB','RGBA'): im=im.convert('RGBA')
                    buf=io.BytesIO();im.save(buf,format='PNG');png_bytes=buf.getvalue()
            except Exception:
                if shutil.which('ffmpeg'):
                    res=subprocess.run(['ffmpeg','-v','error','-i',p,'-frames:v','1','-f','image2pipe','-vcodec','png','-'],capture_output=True,timeout=8)
                    if res.returncode==0 and res.stdout.startswith(b'\x89PNG\r\n\x1a\n'): png_bytes=res.stdout
        if not png_bytes: raise ValueError('Could not decode this image for clipboard copy')
        subprocess.run(['wl-copy','--type','image/png'],input=png_bytes,check=True,timeout=5)
        return Path(p).name
    def read_clipboard(self):
        for mime in ('x-special/gnome-copied-files','text/uri-list'):
            p=subprocess.run(['wl-paste','--no-newline','--type',mime],capture_output=True,text=True,timeout=3)
            if p.returncode==0:
                lines=p.stdout.splitlines();cut=bool(lines and lines[0]=='cut');uris=[s for s in lines if '://' in s and not s.startswith('#')]
                if uris:return {'sources':uris,'cut':cut}
        raise ValueError('The clipboard does not contain files')

class Bridge:
    def __init__(self):
        self.output=threading.Lock();self.files=Files(emit=self.emit);self.pool=concurrent.futures.ThreadPoolExecutor(max_workers=4);self.jobs=concurrent.futures.ThreadPoolExecutor(max_workers=1);self.usage_pool=concurrent.futures.ThreadPoolExecutor(max_workers=1);self.cancels={};self.usage_cancel=None
    def emit(self,data):
        with self.output:print(json.dumps(data,ensure_ascii=False),flush=True)
    def handle(self,msg):
        ident=msg.get('id');op=msg.get('op')
        try:
            if op=='init':
                settings={};colors={}
                try:settings=json.loads((BASE/'settings.json').read_text())
                except (OSError,ValueError):pass
                try:colors=json.loads((BASE/'cache/palette.json').read_text())
                except (OSError,ValueError):pass
                self.emit({'init':{'home':Path.home().as_uri(),'places':self.files.places(),'disks':self.files.disks(),'preferences':self.files.preferences(),'config':settings,'palette':colors}})
            elif op=='disks':self.emit({'disks':self.files.disks(),'id':ident})
            elif op=='properties':self.emit({'properties':self.files.properties(msg['uri']),'id':ident})
            elif op=='folder-usage':
                token=msg['_cancel']
                self.files.folder_usage(msg['uri'],token,report=lambda data:self.emit({'usage':data,'id':ident}))
            elif op=='list':self.emit({'listing':self.files.list(msg),'id':ident})
            elif op=='preview':self.emit({'preview':self.files.preview(msg['uri']),'id':ident})
            elif op=='save':self.files.save(msg)
            elif op=='clipboard':self.files.clipboard(msg);self.emit({'notice':'Cut to clipboard' if msg.get('cut') else 'Copied to clipboard'})
            elif op=='copy-name':n=self.files.copy_name(msg.get('sources',[]));self.emit({'notice':'Copied name to clipboard' if n==1 else f'Copied {n} names to clipboard'})
            elif op=='copy-path':n=self.files.copy_path(msg.get('sources',[]));self.emit({'notice':'Copied path to clipboard' if n==1 else f'Copied {n} paths to clipboard'})
            elif op=='copy-image':name=self.files.copy_image(msg.get('uri',''));self.emit({'notice':f'Copied image ({name}) to clipboard'})
            elif op=='paste':self.emit({'clipboard':self.files.read_clipboard(),'id':ident})
            elif op=='open':
                self.files.open_file(msg['uri'])
            elif op=='open-with-list':
                f=file(msg['uri']);mime=f.query_info('standard::content-type',Gio.FileQueryInfoFlags.NONE,None).get_content_type();apps=Gio.AppInfo.get_all_for_type(mime or 'application/octet-stream')
                entries=[{'id':a.get_id(),'name':a.get_display_name()} for a in apps if a.get_id() and a.get_id()!='gooba-media.desktop']
                from media_library import kind
                if f.get_path() and kind(Path(f.get_path())):entries.insert(0,{'id':'gooba-media.desktop','name':'Gooba Media'})
                self.emit({'openWith':entries,'id':ident})
            elif op=='open-with':self.files.open_file(msg['uri'],msg['app'],remember=bool(msg.get('remember',True)))
            elif op=='picker-finish':
                target=msg.get('resultFile','')
                uris=list(msg.get('uris') or [])
                if msg.get('ok') and msg.get('expandFolders'):
                    expanded=[];seen=set()
                    for u in uris:
                        p=file(u).get_path()
                        if p and os.path.isdir(p):
                            stack=[p]
                            while stack and len(expanded)<10000:
                                cur=stack.pop()
                                try:
                                    entries=sorted(os.scandir(cur),key=lambda e:e.name.casefold())
                                except OSError:continue
                                dirs=[]
                                for e in entries:
                                    try:
                                        if e.is_symlink():continue
                                        if e.is_dir(follow_symlinks=False):dirs.append(e.path)
                                        elif e.is_file(follow_symlinks=False):
                                            eu=Path(e.path).as_uri()
                                            if eu not in seen:seen.add(eu);expanded.append(eu)
                                            if len(expanded)>=10000:break
                                    except OSError:continue
                                stack.extend(reversed(dirs))
                        else:
                            if u not in seen:seen.add(u);expanded.append(u)
                    uris=expanded
                if target:atomic_json(Path(target),{'ok':bool(msg.get('ok')) and bool(uris),'uris':uris})
                self.emit({'pickerClosed':True,'id':ident})
            elif op=='terminal':
                from app_launch import launch_plan
                from core import Config
                path=file(msg['uri']).get_path()
                if not path:raise ValueError('Open a terminal in a local or mounted folder')
                cfg=Config(BASE/'settings.json');cmd,env=launch_plan(cfg.data['applications']['terminal'],'terminal',BASE)
                subprocess.Popen(cmd,cwd=path,env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
            elif op=='operation':
                token=self.cancels[ident];self.emit({'job':{'id':ident,'action':msg['action'],'finished':False,'current':0,'total':0}})
                try:done=self.files.operation(msg,token);self.emit({'job':{'id':ident,'action':msg['action'],'finished':True,'count':len(done)}})
                except Exception as e:self.emit({'job':{'id':ident,'action':msg['action'],'finished':True,'error':str(e)}})
                finally:self.cancels.pop(ident,None)
        except Exception as e:self.emit({'error':str(e),'id':ident,'op':op})
    def main(self):
        for line in sys.stdin:
            try:
                msg=json.loads(line)
                if msg.get('op')=='cancel':
                    token=self.cancels.get(msg.get('id'))
                    if token:token.cancel()
                elif msg.get('op')=='cancel-usage':
                    if self.usage_cancel:self.usage_cancel.set()
                elif msg.get('op')=='folder-usage':
                    if self.usage_cancel:self.usage_cancel.set()
                    token=threading.Event();self.usage_cancel=token;msg['_cancel']=token
                    self.usage_pool.submit(self.handle,msg)
                elif msg.get('op')=='operation':
                    self.cancels[msg['id']]=Gio.Cancellable();self.jobs.submit(self.handle,msg)
                else:self.pool.submit(self.handle,msg)
            except Exception as e:self.emit({'error':str(e)})
        if self.usage_cancel:self.usage_cancel.set()
        for token in list(self.cancels.values()):token.cancel()
        self.usage_pool.shutdown(wait=True)
        self.jobs.shutdown(wait=True);self.pool.shutdown(wait=True)
if __name__=='__main__':Bridge().main()
