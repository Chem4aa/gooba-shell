"""Generate Gooba-owned palette files without depending on another shell."""
import colorsys,json,re
from fastfetch_theme import fastfetch_config
from gooba_icons import write_icons
from desktop_palette import zsh_colors,openrgb_profile

def write_theme_files(config, cache, palette):
    for key in ('accent','background','card','text','muted','border'):
        if not re.fullmatch(r'#[0-9a-fA-F]{6}',palette[key]):raise ValueError('Invalid palette')
    write_icons(config,palette)
    colors={'primary':'accent','inversePrimary':'accent','onPrimary':'background',
            'onSurfaceVariant':'border','outline':'border','secondary':'muted','surfaceContainer':'background'}
    def write(path,text):
        path.parent.mkdir(parents=True,exist_ok=True)
        tmp=path.with_suffix('.tmp');tmp.write_text(text);tmp.replace(path)
    write(config/'hypr/colors.lua','return {\n'+''.join('  '+key+' = '+json.dumps(palette[value][1:])+',\n' for key,value in colors.items())+'}\n')
    # Keep ANSI semantic colors distinct while sharing the wallpaper palette's saturation.
    rgb=[int(palette['accent'][i:i+2],16)/255 for i in (1,3,5)]
    _,_,sat=colorsys.rgb_to_hls(*rgb)
    def tint(hue,light):return '#'+''.join(f'{round(v*255):02x}' for v in colorsys.hls_to_rgb(hue,light,min(.65,max(.35,sat))))
    dark=palette.get('mode','dark')=='dark'
    ansi=[palette['background']]+[tint(h,.65 if dark else .38) for h in (0,.3,.14,.6,.82,.5)]+[palette['text']]
    ansi+=[palette['border']]+[tint(h,.77 if dark else .48) for h in (0,.3,.14,.6,.82,.5)]+[palette['text']]
    osc=lambda key,value:'\033]'+str(key)+';'+value+'\033\\'
    seq=''.join(osc('4;'+str(i),v) for i,v in enumerate(ansi))
    seq+=osc(10,palette['text'])+osc(11,palette['background'])+osc(12,palette['accent'])
    write(cache/'theme/sequences.txt',seq)
    foot='[colors]\nforeground='+palette['text'][1:]+'\nbackground='+palette['background'][1:]+'\n'
    foot+=''.join(('regular' if i<8 else 'bright')+str(i%8)+'='+c[1:]+'\n' for i,c in enumerate(ansi))
    write(cache/'theme/foot.ini',foot)

    kitty='background '+palette['background']+'\nforeground '+palette['text']+'\ncursor '+palette['accent']+'\nselection_background '+palette['accent']+'\nselection_foreground '+palette['background']+'\n'
    kitty+=''.join('color'+str(i)+' '+value+'\n' for i,value in enumerate(ansi))
    write(cache/'theme/kitty.conf',kitty)
    write(cache/'theme/foot-launch.ini','include='+str(config.parent/'foot/foot.ini')+'\ninclude='+str(cache/'theme/foot.ini')+'\n')
    css='@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained'+('-dark' if dark else '')+'.css");\n'
    names={'theme_bg_color':'background','theme_fg_color':'text','theme_base_color':'card','theme_text_color':'text','theme_selected_bg_color':'accent','theme_selected_fg_color':'background','theme_unfocused_bg_color':'background','theme_unfocused_fg_color':'muted','borders':'border','accent_color':'accent','accent_bg_color':'accent','accent_fg_color':'background'}
    css+=''.join('@define-color '+name+' '+palette[key]+';\n' for name,key in names.items())
    css+='window, dialog, .background { background-color: @theme_bg_color; color: @theme_fg_color; }\nheaderbar, toolbar, menubar { background-image: none; background-color: @theme_base_color; color: @theme_fg_color; }\n.view, treeview, iconview, textview text, entry { background-color: @theme_base_color; color: @theme_text_color; }\nbutton { background-image: none; background-color: @theme_base_color; color: @theme_fg_color; border-color: @borders; }\n*:selected, selection, button:checked { background-color: @theme_selected_bg_color; color: @theme_selected_fg_color; }\n'
    # Unique variable names keep unrelated user/global theme definitions from
    # overriding the palette in Gooba's explicitly selected GTK theme.
    for name in sorted(names,key=len,reverse=True):
        css=css.replace('@'+name+';', '@gooba_'+name+';').replace('@'+name+' ', '@gooba_'+name+' ').replace('@define-color '+name+' ', '@define-color gooba_'+name+' ')
    css+='window:backdrop, .background:backdrop { background-color: @gooba_theme_bg_color; color: @gooba_theme_fg_color; }\n.sidebar, .sidebar:backdrop, menu, popover { background-color: @gooba_theme_base_color; color: @gooba_theme_fg_color; }\n'
    write(config/'share/themes/Gooba/gtk-3.0/gtk.css',css)
    write(config/'share/themes/Gooba/index.theme','[Desktop Entry]\nName=Gooba\nType=X-GNOME-Metatheme\n[X-GNOME-Metatheme]\nGtkTheme=Gooba\n')

    write(cache/"theme/fastfetch.json",fastfetch_config(config,palette))

    write(cache/'theme/zsh-colors.zsh',zsh_colors(palette,ansi))
    # A user-provided template opts in without probing or changing RGB hardware.
    template=config/'openrgb/template.json'
    if template.is_file():
        try:
            profile=openrgb_profile(json.loads(template.read_text()),palette)
        except (ValueError,TypeError,AttributeError):
            pass  # An invalid optional RGB template must not break the shell theme.
        else:
            write(cache/'theme/Gooba Shell.json',profile)
