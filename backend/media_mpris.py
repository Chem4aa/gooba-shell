"""MPRIS bridge: the QML player owns decoding; D-Bus only carries controls/state."""
import hashlib,os,threading
import gi
gi.require_version('Gio','2.0')
from gi.repository import Gio,GLib
BASE='org.mpris.MediaPlayer2';PLAYER=BASE+'.Player';PATH='/org/mpris/MediaPlayer2'
XML='''<node><interface name="org.mpris.MediaPlayer2">
<method name="Raise"/><method name="Quit"/>
<property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
<property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
<property name="DesktopEntry" type="s" access="read"/><property name="SupportedUriSchemes" type="as" access="read"/>
<property name="SupportedMimeTypes" type="as" access="read"/></interface>
<interface name="org.mpris.MediaPlayer2.Player">
<method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
<method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
<method name="SetPosition"><arg name="TrackId" type="o" direction="in"/><arg name="Position" type="x" direction="in"/></method>
<method name="OpenUri"><arg name="Uri" type="s" direction="in"/></method>
<signal name="Seeked"><arg name="Position" type="x"/></signal>
<property name="PlaybackStatus" type="s" access="read"/><property name="LoopStatus" type="s" access="readwrite"/>
<property name="Rate" type="d" access="readwrite"/><property name="Shuffle" type="b" access="readwrite"/>
<property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="readwrite"/>
<property name="Position" type="x" access="read"/><property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
<property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
<property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
<property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
</interface></node>'''
def properties(state):
 v=GLib.Variant;uri=state.get('uri','');track='/org/mpris/MediaPlayer2/track/'+hashlib.sha256(uri.encode()).hexdigest()
 metadata={'mpris:trackid':v('o',track),'mpris:length':v('x',int(state.get('duration',0))*1000),'xesam:url':v('s',uri),'mpris:artUrl':v('s',str(state.get('art',''))),'xesam:title':v('s',str(state.get('title',''))),'xesam:artist':v('as',[str(state.get('artist',''))])} if uri else {}
 return {'PlaybackStatus':v('s',state.get('status') if state.get('status') in ('Playing','Paused','Stopped') else 'Playing' if state.get('playing') else 'Paused' if uri else 'Stopped'),'LoopStatus':v('s',{'off':'None','one':'Track','all':'Playlist'}.get(state.get('repeat'),'None')),'Rate':v('d',float(state.get('rate',1))),'Shuffle':v('b',bool(state.get('shuffle'))),'Metadata':v('a{sv}',metadata),'Volume':v('d',float(state.get('volume',.7))),'Position':v('x',int(state.get('position',0))*1000),'MinimumRate':v('d',.25),'MaximumRate':v('d',3),'CanGoNext':v('b',bool(state.get('hasNext'))),'CanGoPrevious':v('b',bool(state.get('hasPrevious'))),'CanPlay':v('b',bool(uri)),'CanPause':v('b',bool(uri)),'CanSeek':v('b',bool(state.get('seekable'))),'CanControl':v('b',True)}
class Mpris:
 def __init__(self,emit):
  from media_library import MIMES
  self.emit=emit;self.state={};self.props=properties({});v=GLib.Variant
  self.base={'CanQuit':v('b',True),'CanRaise':v('b',True),'HasTrackList':v('b',False),'Identity':v('s','Gooba Media'),'DesktopEntry':v('s','gooba-media'),'SupportedUriSchemes':v('as',['file']),'SupportedMimeTypes':v('as',[m for m in MIMES.split(';') if m.startswith(('audio/','video/'))])}
  self.connection=Gio.bus_get_sync(Gio.BusType.SESSION,None)
  self.registrations=[self.connection.register_object(PATH,i,self.call,self.get,self.set) for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces]
  self.owner=Gio.bus_own_name_on_connection(self.connection,BASE+'.GoobaMedia.instance'+str(os.getpid()),Gio.BusNameOwnerFlags.NONE,None,None)
  self.loop=GLib.MainLoop();self.thread=threading.Thread(target=self.loop.run,daemon=True);self.thread.start()
 def get(self,connection,sender,path,interface,name):return (self.base if interface==BASE else self.props).get(name)
 def set(self,connection,sender,path,interface,name,value):
  if interface!=PLAYER or name not in ('Volume','Rate','LoopStatus','Shuffle'):return False
  val=value.unpack()
  if name=='LoopStatus' and val not in ('None','Track','Playlist'):return False
  if name=='Rate' and not .25<=val<=3:return False
  if name=='Volume' and not 0<=val<=1:return False
  self.emit({'control':name,'value':val});return True
 def call(self,connection,sender,path,interface,method,parameters,invocation):
  values=parameters.unpack();value=values[0] if values else None
  if method=='SetPosition':
   metadata=self.props['Metadata'].unpack()
   if values[0]!=metadata.get('mpris:trackid'):invocation.return_value(None);return
   value=values[1]
  if method=='OpenUri':
   try:
    from media_library import item
    item(value)
   except ValueError as e:invocation.return_dbus_error('org.mpris.MediaPlayer2.InvalidUri',str(e));return
  self.emit({'control':method,'value':value});invocation.return_value(None)
 def update(self,state):
  new=properties(state);old=self.props;self.props=new;self.state=state
  changed={k:v for k,v in new.items() if k!='Position' and (k not in old or not v.equal(old[k]))}
  if changed:self.connection.emit_signal(None,PATH,'org.freedesktop.DBus.Properties','PropertiesChanged',GLib.Variant('(sa{sv}as)',(PLAYER,changed,[])))
 def seeked(self,position):
  self.connection.emit_signal(None,PATH,PLAYER,'Seeked',GLib.Variant('(x)',(max(0,position)*1000,)))
 def close(self):
  Gio.bus_unown_name(self.owner)
  for handle in self.registrations:self.connection.unregister_object(handle)
  self.loop.quit();self.thread.join(timeout=2)
