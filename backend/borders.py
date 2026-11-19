"""Hyprland border colors from the same palette as the shell."""
import re

def border_config(palette):
    def color(key):
        value=palette[key]
        if not re.fullmatch(r"#[0-9a-fA-F]{6}",value):
            raise ValueError("Invalid palette color")
        return '"rgba('+value[1:]+'ff)"'
    active,inactive=color('accent'),color('border')
    text=color('background') if 'background' in palette else inactive
    return ('hl.config({general={col={active_border='+active+',inactive_border='+inactive+
            '}},group={col={border_active='+active+',border_inactive='+inactive+
            ',border_locked_active='+active+',border_locked_inactive='+inactive+'},groupbar={text_color='+text+',col={active='+active+',inactive='+inactive+',locked_active='+active+',locked_inactive='+inactive+'}}},decoration={shadow={color='+inactive+'}}})\n')
