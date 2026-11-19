"""Avoid compositor slides on surfaces that animate their own shape."""
SHELL_RULES = 'hl.layer_rule({match={namespace="gooba-game-overlay"}, no_anim=true})\nhl.window_rule({name="gooba-wallpaper-liquid",match={title="^gooba shell · Wallpapers$"},no_anim=true,border_size=0,no_shadow=true})\n'

SHELL_RULES += 'hl.layer_rule({match={namespace="gooba-wallpapers"}, no_anim=true})\n'

# Keep the monitor's chosen picture mode stable when a video becomes fullscreen.
# Content-type autoswitch can trigger a hardware blank; HDR is manually selectable.
FULLSCREEN_RULES = '''hl.config({render={send_content_type=false,cm_auto_hdr=0}})
hl.window_rule({name="gooba-fullscreen-instant",match={fullscreen=true},no_anim=true})
'''
SHELL_RULES += FULLSCREEN_RULES
