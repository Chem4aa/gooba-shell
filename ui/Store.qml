pragma Singleton
import QtQuick
import Quickshell
import "Defaults.js" as Defaults
QtObject {
    id: root
    property var config: JSON.parse(JSON.stringify(Defaults.config))
    readonly property string shellTheme: (config && config.appearance && config.appearance.theme) || "slime"
    readonly property bool slimeTheme: shellTheme !== "legacy"
    readonly property bool glassEffect: !config || !config.appearance || config.appearance.glassEffect !== false
    readonly property real surfaceAlpha: (config && config.appearance && typeof config.appearance.opacity === "number") ? config.appearance.opacity : 0.9
    readonly property var secondaryPanels: ["wallpaper", "search", "sound", "devices", "specials", "weather", "calendar"]
    readonly property bool isSecondaryPanel: secondaryPanels.indexOf(panel) >= 0
    readonly property string brandIconValue: (config && config.appearance && config.appearance.mainIcon) || "isle"
    readonly property bool brandIconIsImage: brandIconValue.startsWith("file://") || brandIconValue.startsWith("/")
    readonly property string brandIconName: brandIconIsImage ? "isle" : brandIconValue
    readonly property url brandIconSource: brandIconIsImage ? (brandIconValue.startsWith("file://") ? brandIconValue : "file://" + brandIconValue) : ""
    property var appearanceAssets: ({icons:[],cursors:[],fonts:[]})
    property string appearanceError:""
    property var themeIcons: ({})
    function themedIcon(name) { return themeIcons[name] || Quickshell.iconPath(name,true); }
    property var catalog: Defaults.catalog
    property var state: ({user:"", hostname:"", volume:0, battery:-1, brightness:-1, cpu:0, memory:0, gpus:[], media:({title:"Nothing playing",artist:"",art:"",status:""}),monitors:[],players:({}),posters:({}),fullscreenMonitors:[]})
    property var runningWindows: []
    property string _windowsKey: ""
    onStateChanged: {
        let wins=state && state.windows ? state.windows : [];
        let key=JSON.stringify(wins);
        if(key!==_windowsKey){_windowsKey=key;runningWindows=wins;}
    }
    property var colors: ({accent:"#b9a0f7",background:"#171820",card:"#22232f",text:"#f2eff9",muted:"#aaa6bb",border:"#494253",mode:"dark"})
    property var transport: null
    property bool connected: false
    property bool restarting:false
    signal flushDrafts()
    function restartShell(){if(restarting)return;flushDrafts();restarting=true;send({op:"shell-restart"});}
    property bool expanded: false
    property string dashboardMonitor: ""
    property var audioLevels: [0,0,0,0,0]
    property var screenNames: []
    onScreenNamesChanged:if((expanded || gameOpen) && screenNames.indexOf(dashboardMonitor)<0)close()
    property bool gameOpen: false
    property var displays: []
    property var displayPreview: null
    property double displayNow: Date.now()/1000
    property Timer displayTimer: Timer { interval:1000;repeat:true;running:root.displayPreview!==null;onTriggered:{root.displayNow=Date.now()/1000;root.send({op:"displays-status"});} }
    property var shortcuts: []
    property var weather: ({})
    property bool weatherLoading: false
    property string weatherError: ""
    property var calendarEvents: ({})
    property bool settingsOpen: false
    property bool noteOpen: false
    property var note: ({text:"",path:"",revision:"",savedText:""})
    property var noteSaved: null
    property var noteSession:null
    property var notePaste:null
    function changeWallpaper(message){send(message);}
    property bool wallpaperOpen: false
    property var wallpaperLibrary: []
    property bool wallpaperLoading: false
    property string wallpaperLibraryError: ""
    property string wallpaperApplied: ""
    property var annotation: null
    property bool annotationSaving:false
    property var updates:({busy:false,installed:"",status:"Not checked yet",release:null,restartRequired:false})
    property var greeter:({enabled:false,activeGreeter:"",activeCommand:"",greetdInstalled:true,greetdEnabled:false,otherDms:[],hasBackup:false,backupGreeter:"",pkexecAvailable:true,restartRequired:false,updateAvailable:false,busy:false,error:""})
    property var security:({running:false,status:"Idle · manual scans only",report:null})
    property var usage:({history:[],cores:[],gpuDetails:[]})
    property string panel: "home"
    property string query: ""
    property var results: []
    property var audioStreams: []
    property string audioError:""
    property bool audioDragging:false
    property var specialWorkspaces:[]
    property var replay:({active:false,starting:false,stopping:false,saving:false,available:true,seconds:60,profile:"balanced",path:"",error:"",estimatedBufferMiB:59.5})
    property var recording:({active:false,available:true,stopping:false,path:""})
    property Timer audioPoll:Timer{interval:2000;repeat:true;running:!root.audioDragging && (root.gameOpen || (root.expanded && (root.panel==="sound" || root.panel==="gamebar")) || (root.settingsOpen && root.section==="Sound"));onTriggered:root.send({op:"audio-refresh"})}
    property var devices: ({audio:[],wifi:[],bluetooth:[]})
    property var tasks: []
    property var applications: []
    property var diagnostics: ({})
    property var notifications: []
    property bool placementPending: false
    property string message: ""
    property var settingsPending: ({})
    property int settingSerial:0
    property string settingsStatus: ""
    property Timer settingsTimeout: Timer {interval:1000;repeat:true;running:Object.keys(root.settingsPending).length>0;onTriggered:{let pending=Object.assign({},root.settingsPending);for(let key of Object.keys(pending))if(Date.now()-pending[key].time>30000){delete pending[key];root.settingsStatus="No save confirmation received. Check the service connection and retry.";}root.settingsPending=pending;}}
    property var banner: null
    property string bannerMonitor: ""
    readonly property bool suppressNotificationPopup:!!state.gameActive
    onSuppressNotificationPopupChanged:if(suppressNotificationPopup)banner=null
    property bool recordingShortcut:false
    property string section: "Island"
    property bool editWidgets: false
    property date now: new Date()
    property Timer clock: Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now=new Date() }
    property Timer messageTimer: Timer { interval: 8000; onTriggered: root.message="" }
    property Timer bannerTimer: Timer { interval: root.config.notifications.timeout*1000; onTriggered: root.banner=null }
    property Timer debounce: Timer { interval: 90; onTriggered: root.send({op:"search",value:root.query}) }
    readonly property color accent: colors.accent
    readonly property color ink: colors.text
    readonly property color muted: colors.muted
    readonly property int motion: (config.gaming.enabled || config.appearance.reducedMotion) ? 0 : config.appearance.animationMs
    function send(msg) { if (transport) transport(msg); }
    function setting(key) { var v=config; for (let p of key.split(".")) v=v[p]; return v; }
    function set(key,value) {
        if(!transport){settingsStatus="Not saved: the settings service is disconnected.";return;}
        let id="setting-"+(++settingSerial),pending=Object.assign({},settingsPending);pending[key]={id:id,time:Date.now()};settingsPending=pending;settingsStatus="Saving changes…";
        send({op:"set",key:key,value:value,id:id});
    }
    readonly property string mainMonitor: {
        let pref = (config && config.displays && config.displays.main) || "";
        if (pref && screenNames.indexOf(pref) >= 0) return pref;
        let isl = (config && config.island && config.island.monitor) || "";
        if (isl && screenNames.indexOf(isl) >= 0) return isl;
        return screenNames[0] || "";
    }
    function activeMonitor() {let m=state.monitors.find(m=>m.focused);return m?m.name:mainMonitor;}
    function open(name, monitor) { if(name==="gamebar"){let target=monitor || activeMonitor();let wasOpen=gameOpen;close();dashboardMonitor=target;gameOpen=!wasOpen;if(gameOpen)send({op:"audio-refresh"});return;} gameOpen=false; dashboardMonitor=monitor || (expanded?dashboardMonitor:activeMonitor()); panel=name==="modules"?"tasks":name || "home"; query=""; if(panel==="notepad"){noteOpen=true;expanded=false;send({op:"open",value:false});send({op:"note-current"});return;} if(panel==="wallpaper"){if(slimeTheme){wallpaperOpen=false;expanded=true;send({op:"open",value:true});send({op:"wallpaper-library"});return;}wallpaperOpen=true;expanded=false;send({op:"open",value:false});send({op:"wallpaper-library"});return;} if(panel==="settings"){settingsOpen=true;expanded=false;send({op:"open",value:false});return;} expanded=true;send({op:"open",value:true});if(panel==="devices" || panel==="sound")send({op:"devices"});if(panel==="tasks")send({op:"tasks"});if(panel==="usage")send({op:"usage"}); }
    function close() { gameOpen=false; expanded=false; query=""; send({op:"open",value:false}); }
    function closeSettings() { recordingShortcut=false;settingsOpen=false; }
    function toggle(monitor) { if(expanded && (!monitor || monitor===dashboardMonitor))close();else open("home",monitor); }
    function back() { if(panel!=="home"){panel="home";query="";}else close(); }
    function search(text) { query=text; panel="search"; debounce.restart(); }
    function activate(row) { if(!row)return; if(row.kind==="app" || row.kind==="window")close(); send({op:"activate",kind:row.kind,value:row.id}); }
    function receive(m) {
        if(m.updates)updates=m.updates;
        if(m.greeter)greeter=m.greeter;
        if(m.updateAvailable)notify({id:-Date.now(),app:"Gooba Shell",summary:"Shell update available",body:m.updateAvailable+" is available. Open Settings → Advanced to install it.",icon:"system-software-update",image:"",silent:true});
        if(m.security)security=m.security;
        if(m.usage)usage=m.usage;
        if(m.restartError){restarting=false;message=m.restartError;}
        if(m.appearanceAssets!==undefined)appearanceAssets=m.appearanceAssets;
        if(m.appearanceError!==undefined)appearanceError=m.appearanceError;
        if(m.themeIcons!==undefined)themeIcons=m.themeIcons;
        if(m.settingResult){let r=m.settingResult,pending=Object.assign({},settingsPending);if(pending[r.key]&&pending[r.key].id===r.id){delete pending[r.key];settingsPending=pending;settingsStatus=r.error?(r.saved?"Saved; not applied yet: ":"Not saved: ")+r.error:(Object.keys(pending).length?"Saving changes…":"Changes saved");}}
        if(m.displays!==undefined) displays=m.displays;
        if(m.displayPreview!==undefined){displayNow=Date.now()/1000;displayPreview=m.displayPreview;}
        connected=true;
        if(m.wallpaperLibrary!==undefined)wallpaperLibrary=m.wallpaperLibrary;
        if(m.wallpaperLoading!==undefined)wallpaperLoading=m.wallpaperLoading;
        if(m.wallpaperLibraryError!==undefined)wallpaperLibraryError=m.wallpaperLibraryError;
        if(m.wallpaperApplied)wallpaperApplied=m.wallpaperApplied;
        if(m.annotation){close();message="";annotationSaving=false;annotation=m.annotation;}
        if(m.annotationSaved){annotationSaving=false;annotation=null;}
        if(m.error)annotationSaving=false;
        if(m.note)note=m.note;
        if(m.noteSession)noteSession=m.noteSession;
        if(m.notePaste)notePaste=m.notePaste;
        if(m.noteSaved)noteSaved=m.noteSaved;
        if(m.config){config=m.config;if(config.notifications.dnd)banner=null;}
        if(m.catalog && JSON.stringify(m.catalog)!==JSON.stringify(catalog))catalog=m.catalog;
        if(m.shortcuts)shortcuts=m.shortcuts;
        if(m.weather)weather=m.weather;
        if(m.weatherLoading!==undefined)weatherLoading=m.weatherLoading;
        if(m.weatherError!==undefined)weatherError=m.weatherError;
        if(m.calendarEvents!==undefined)calendarEvents=m.calendarEvents;
        if(m.layoutChanged)notify({id:-Date.now(),app:"gooba shell",summary:"Keyboard layout",body:m.layoutChanged,icon:"input-keyboard",silent:true});
        if(m.debugNotify)notify(m.debugNotify);
        if(m.usageAlert)notify(m.usageAlert);
        if(m.state)state=Object.assign({},state,m.state);
        if(m.palette)colors=m.palette;
        if(m.results && m.query===query.trim())results=m.results;
        if(m.devices)devices=m.devices;
        if(m.audioDevices)devices=Object.assign({},devices,{audio:m.audioDevices});
        if(m.audioStreams && !audioDragging)audioStreams=m.audioStreams;
        if(m.audioError!==undefined)audioError=m.audioError;
        if(m.specialWorkspaces)specialWorkspaces=m.specialWorkspaces;
        if(m.replay)replay=m.replay;
        if(m.replayError)notify({id:-Date.now(),app:"Gooba Shell",summary:"Instant Replay",body:m.replayError,icon:"camera-video",silent:true});
        if(m.replaySaved)notify({id:-Date.now(),app:"Gooba Shell",summary:"Clip saved",body:m.replaySaved,icon:"camera-video",silent:true});
        if(m.recording)recording=m.recording;
        if(m.recordingError)notify({id:-Date.now(),app:"gooba shell",summary:"Recording ended",body:m.recordingError,icon:"camera-video",silent:true});
        if(m.tasks)tasks=m.tasks;
        if(m.applications)applications=m.applications;
        if(m.diagnostics)diagnostics=m.diagnostics;
        if(m.placementPending!==undefined)placementPending=m.placementPending;
        if(m.audioLevels)audioLevels=m.audioLevels;
        if(m.ui==="toggle")toggle(m.monitor);
        if(m.ui==="panel")open(m.panel,m.monitor);
        if(m.ui==="close")close();
        if(m.error || m.notice){message=m.error || m.notice;messageTimer.restart();}
    }
    function reorder(key,index,direction) {
        let list=setting(key).slice(); let dest=index+direction;
        if(dest<0 || dest>=list.length)return;
        let temp=list[index];list[index]=list[dest];list[dest]=temp;set(key,list);
    }
    function moduleToggle(key,name) {
        let list=setting(key).slice();let idx=list.indexOf(name);
        if(idx<0)list.push(name);else list.splice(idx,1);set(key,list);
    }
    function notify(n) {
        let list=notifications.filter(old=>old.id!==n.id);list.unshift(n);
        notifications=list.slice(0,config.notifications.historyLimit);
        for(let old of list.slice(config.notifications.historyLimit)){if(old.live)old.live.dismiss();}
        if(!config.notifications.dnd){
            if(config.notifications.sound && !n.silent)send(n.soundFile?{op:"notification-sound",file:n.soundFile}:{op:"notification-sound"});
            if(!suppressNotificationPopup){
                bannerMonitor=config.notifications.monitorMode==="active"?activeMonitor():(config.notifications.monitor || mainMonitor);
                banner=n;bannerTimer.restart();
            }
        }
    }
    function dismissById(id) {
        let index=notifications.findIndex(n=>n.id===id);
        if(index>=0)dismissNotification(index);
        else banner=null;
    }
    function dismissNotification(index) {
        let list=notifications.slice();let n=list[index];
        if(!n)return;
        list.splice(index,1);notifications=list;
        if(banner && banner.id===n.id)banner=null;
        if(n.live)n.live.dismiss();
    }
    function notificationClosed(id) {
        let list=notifications.slice();let index=list.findIndex(n=>n.id===id);
        if(index>=0){list[index]=Object.assign({},list[index],{live:null});notifications=list;}
        if(banner && banner.id===id)banner=null;
    }
    function pretty(name) {return ({gamebar:"Game bar",specials:"Special workspaces",sound:"Audio",fileExplorer:"Files"})[name] || name.charAt(0).toUpperCase()+name.slice(1);}
}
