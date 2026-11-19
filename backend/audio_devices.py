"""Extract selectable audio sinks/sources from WirePlumber's status tree."""
import re

def parse_audio_devices(status):
    rows=[]; direction=''; audio=False
    for line in status.splitlines():
        if line.strip()=='Audio':audio=True;direction='';continue
        if line.strip() in ('Video','Settings'):audio=False;direction='';continue
        if not audio:continue
        if 'Sinks:' in line:direction='output'
        elif 'Sources:' in line:direction='input'
        elif any(section in line for section in ('Filters:','Streams:','Devices:')):direction=''
        match=re.search(r'(\d+)\.\s+(.+?)(?:\s+\[|$)',line)
        if direction and match:
            rows.append({'id':int(match[1]),'name':match[2],'direction':direction,'default':'*' in line[:match.start()]})
    return rows


async def select_audio_device(node_id, run):
    """Set the default and route existing playback using WirePlumber metadata.

    PipeWire global node IDs identify streams; target.object uses the destination's
    stable object serial, not a PulseAudio sink index or a display label.
    """
    import json

    async def graph():
        output,error=await run('pw-dump')
        if error: raise ValueError('Could not inspect audio devices: '+error)
        return {int(n['id']): n.get('info',{}).get('props',{})
                for n in json.loads(output) if n.get('type')=='PipeWire:Interface:Node'}

    nodes=await graph()
    node_id=int(node_id)
    target=nodes.get(node_id,{})
    kind=target.get('media.class')
    if kind not in ('Audio/Sink','Audio/Source'):
        raise ValueError('This audio device is no longer available. Refresh devices and try again.')
    serial=target.get('object.serial')
    if serial is None: raise ValueError('Audio device has no routing identifier')
    _,error=await run('wpctl','set-default',str(node_id))
    if error: raise ValueError('Could not change default audio device: '+error)
    # Output switching must also move applications already playing. Do not move
    # recording/monitor streams (including the shell visualizer) to a speaker.
    if kind!='Audio/Sink': return
    failures=[]
    for stream,props in nodes.items():
        if props.get('media.class')!='Stream/Output/Audio': continue
        _,error=await run('pw-metadata','-n','default',str(stream),'target.object',str(serial),'Spa:Id')
        if error: failures.append((stream,error))
    if failures:
        # Apps can close between the snapshot and routing; that is not a failure.
        current=await graph()
        errors=[error for stream,error in failures if stream in current]
        if errors: raise ValueError('Default output changed, but some playing apps could not be moved: '+errors[0])
