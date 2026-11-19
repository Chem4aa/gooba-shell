"""Playback-stream mixer through PipeWire's PulseAudio compatibility service."""
import json

def streams_from_json(text):
    rows=[]
    for s in json.loads(text):
        props=s.get('properties',{});channels=list(s.get('volume',{}).values())
        volume=sum(c.get('value',0) for c in channels)/max(1,len(channels))/65536
        rows.append({'id':int(s['index']),'serial':str(props.get('object.serial',s['index'])),
          'name':props.get('application.name') or props.get('media.name') or 'Audio application',
          'detail':props.get('media.name',''),'icon':props.get('application.icon_name','audio-x-generic'),
          'volume':volume,'muted':bool(s.get('mute',False))})
    return rows

async def playback_streams(run):
    text,error=await run('pactl','-f','json','list','sink-inputs')
    if error:raise ValueError('Application mixer unavailable: '+error)
    return streams_from_json(text)

async def change_stream(msg,run):
    rows=await playback_streams(run)
    target=next((s for s in rows if s['id']==int(msg['id']) and s['serial']==str(msg['serial'])),None)
    if not target:raise ValueError('This audio stream has closed. Refresh the mixer.')
    if msg['op']=='stream-volume':
        value=max(0,min(1,float(msg['value'])))
        args=['pactl','set-sink-input-volume',str(target['id']),str(round(value*65536))]
    else:args=['pactl','set-sink-input-mute',str(target['id']),'toggle']
    _,error=await run(*args)
    if error:raise ValueError(error)
