"""Validate workspace names and expose existing Hyprland special workspaces."""
import re

def names(value):
    rows=[v.strip() for v in value.split(',') if v.strip()]
    if len(rows)>12 or len(set(rows))!=len(rows) or any(not re.fullmatch(r'[a-z][a-z0-9_-]{0,23}',v) for v in rows):
        raise ValueError('Use up to 12 unique workspace names: lowercase letters, numbers, underscores or hyphens')
    return rows

def workspace_rows(config,clients):
    return [{'name':name,'windows':[{'address':c['address'],'title':c.get('title') or c.get('class','Window')}
             for c in clients if c.get('workspace',{}).get('name')=='special:'+name]}
            for name in names(config)]
