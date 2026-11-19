"""XKB keyboard catalog and Gooba-owned Hyprland input/spacing preferences."""
import json
from pathlib import Path
import xml.etree.ElementTree as ET

def keyboard_layouts():
    try:
        root=ET.parse('/usr/share/X11/xkb/rules/evdev.xml').getroot()
        return {n.findtext('configItem/name'): {'label':n.findtext('configItem/description'),
                  'variants': ['']+[v.findtext('configItem/name') for v in n.findall('variantList/variant')],
                  'variantLabels':dict([('','Standard')]+[(v.findtext('configItem/name'),v.findtext('configItem/description')) for v in n.findall('variantList/variant')])}
                for n in root.findall('layoutList/layout')}
    except (OSError,ET.ParseError):
        return {k:{'label':v,'variants':['']} for k,v in [('us','English (US)'),('latam','Spanish (Latin American)'),('es','Spanish')]}
LAYOUTS=keyboard_layouts()
SWITCHES={'alt-shift':'grp:alt_shift_toggle','ctrl-shift':'grp:ctrl_shift_toggle','caps-lock':'grp:caps_toggle','none':''}

def validate_desktop(config):
    k=config['keyboard']
    for field,variant in [('primary','primaryVariant'),('secondary','secondaryVariant')]:
        code=k[field]
        if field=='secondary' and code=='none':
            if k[variant]:raise ValueError('Clear the second layout variant when disabling that layout')
            continue
        if code not in LAYOUTS or k[variant] not in LAYOUTS[code]['variants']:
            raise ValueError('Unknown keyboard layout or variant: '+code+' / '+k[variant])
    if k['primary']==k['secondary']:raise ValueError('Choose two different keyboard layouts')
    for section,keys in [('keyboard',['repeatRate','repeatDelay']),('windows',['innerGap','outerGap','singleGap','workspaceGap','borderSize','rounding'])]:
        if any(type(config[section][key]) is not int for key in keys):raise ValueError('This setting requires a whole number')

def lua(value):
    if isinstance(value,dict):return '{'+','.join(k+'='+lua(v) for k,v in value.items())+'}'
    if isinstance(value,bool):return 'true' if value else 'false'
    if isinstance(value,str):return json.dumps(value)
    return str(value)

def desktop_config(config, sections=None):
    validate_desktop(config)
    k,m,w=config['keyboard'],config['pointer'],config['windows']
    layouts=[k['primary']];variants=[k['primaryVariant']]
    if k['secondary']!='none':layouts.append(k['secondary']);variants.append(k['secondaryVariant'])
    settings={'input':{'kb_layout':','.join(layouts),'kb_variant':','.join(variants),
        'kb_options':SWITCHES[k['switchShortcut']] if len(layouts)>1 else '',
        'repeat_rate':k['repeatRate'],'repeat_delay':k['repeatDelay'],'numlock_by_default':k['numlock'],
        'sensitivity':m['sensitivity'],'accel_profile':m['acceleration'],'natural_scroll':m['naturalScroll'],
        'scroll_factor':m['scrollSpeed'],'left_handed':m['leftHanded'],
        'touchpad':{'natural_scroll':m['touchpadNatural'],'tap_to_click':m['tapToClick'],
                    'disable_while_typing':m['disableWhileTyping'],'scroll_factor':m['touchpadScroll']}},
        'general':{'gaps_in':w['innerGap'],'gaps_out':w['outerGap'],'gaps_workspaces':w['workspaceGap'],'border_size':w['borderSize']},
        'decoration':{'rounding':w['rounding']}}
    sections=set(sections or ('keyboard','pointer','windows'))
    keyboard_keys={'kb_layout','kb_variant','kb_options','repeat_rate','repeat_delay','numlock_by_default'}
    settings['input']={key:value for key,value in settings['input'].items()
                       if ('keyboard' in sections if key in keyboard_keys else 'pointer' in sections)}
    if not settings['input']:settings.pop('input')
    if 'windows' not in sections:settings.pop('general');settings.pop('decoration')
    code='hl.config('+lua(settings)+')\n'
    for selector in (('w[tv1]s[false]','f[1]s[false]') if 'windows' in sections else ()):
        code+='hl.workspace_rule('+lua({'workspace':selector,'gaps_out':w['singleGap']})+')\n'
    return code


def settings_catalog(catalog,config):
    rows=[dict(row) for row in catalog]
    for row in rows:
        if row['key'] in ('keyboard.primaryVariant','keyboard.secondaryVariant'):
            which='primary' if row['key']=='keyboard.primaryVariant' else 'secondary'
            layout=LAYOUTS.get(config['keyboard'][which],{'variants':['']})
            row.update(kind='choice',options=layout['variants'],optionLabels=layout.get('variantLabels',{'':'Standard'}))
    return rows
