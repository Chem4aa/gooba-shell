#!/usr/bin/env python3
"""Build original Gooba Xcursor assets. Needs rsvg-convert and Pillow only at build time."""
import io,struct,subprocess,sys
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/GoobaCursors';SRC=ROOT/'assets/cursors'
# Soft, tapered shapes, dark silhouettes and a fine light rim stay legible on both themes.
PATHS={
 'left_ptr':('M6 3 C4 2 4 6 4 9 L4 25 Q4 29 7 27 L12 23 L16 30 Q17 32 20 30 L22 29 Q24 28 22 25 L18 20 L24 20 Q28 20 25 17 Z',(6,5)),
 'hand2':('M12 17 V6 Q12 2 15 2 Q18 2 18 6 V14 Q20 12 22 15 Q25 13 27 17 Q30 17 30 21 L28 28 Q27 32 22 32 H16 Q12 32 10 28 L5 21 Q3 17 6 16 Q8 15 12 20 Z',(15,4)),
 'xterm':('M10 5 Q17 5 17 9 V25 Q17 29 10 29 M24 5 Q17 5 17 9 M17 25 Q17 29 24 29',(17,17)),
 'crosshair':('M17 5 V12 M17 22 V29 M5 17 H12 M22 17 H29 M17 16 V18 M16 17 H18',(17,17)),
 'move':('M17 3 L12 8 M17 3 L22 8 M17 3 V31 M17 31 L12 26 M17 31 L22 26 M3 17 L8 12 M3 17 L8 22 M3 17 H31 M31 17 L26 12 M31 17 L26 22',(17,17)),
 'ew-resize':('M3 17 L10 10 M3 17 L10 24 M3 17 H31 M31 17 L24 10 M31 17 L24 24',(17,17)),
 'ns-resize':('M17 3 L10 10 M17 3 L24 10 M17 3 V31 M17 31 L10 24 M17 31 L24 24',(17,17)),
 'nwse-resize':('M5 5 H14 M5 5 V14 M5 5 L29 29 M29 29 H20 M29 29 V20',(17,17)),
 'nesw-resize':('M29 5 H20 M29 5 V14 M29 5 L5 29 M5 29 H14 M5 29 V20',(17,17)),
 'not-allowed':('M29 17 A12 12 0 1 1 5 17 A12 12 0 1 1 29 17 M9 9 L25 25',(17,17)),
 'grab':('M6 19 V13 Q6 9 9 10 V7 Q9 3 12 5 Q13 1 16 4 Q20 2 21 6 Q25 4 26 9 L28 22 Q28 31 20 32 H14 Q9 32 7 27 L3 21 Q2 17 6 19 Z',(17,17)),
 'grabbing':('M7 18 V13 Q7 9 11 11 Q12 7 16 10 Q19 7 22 11 Q26 9 27 14 V24 Q27 32 19 32 H14 Q9 32 7 27 L4 22 Q3 18 7 18 Z',(17,17)),
 'help':('M6 4 Q5 3 5 6 V25 Q5 28 7 26 L12 22 L16 29 Q17 31 19 30 L21 29 Q23 28 21 26 L17 20 L24 19 Q27 18 24 16 Z',(6,5)),
 'wait':('M5 24 C5 16 9 8 17 8 C25 8 29 16 29 24 Q29 30 23 30 H11 Q5 30 5 24 Z',(17,18))}
ALIASES={'left_ptr':['default','arrow','top_left_arrow'],'hand2':['pointer','hand1','9d800788f1b08800ae810202380a0822','e29285e634086352946a0e7090d73106'], 'xterm':['text','ibeam'],'crosshair':['cross','tcross','cell'],'wait':['watch','progress','left_ptr_watch'], 'move':['fleur','all-scroll','size_all'], 'ew-resize':['h_double_arrow','sb_h_double_arrow','col-resize','size_hor','e-resize','w-resize','left_side','right_side'],'ns-resize':['v_double_arrow','sb_v_double_arrow','row-resize','size_ver','n-resize','s-resize','top_side','bottom_side'], 'nwse-resize':['size_fdiag','nw-resize','se-resize','top_left_corner','bottom_right_corner'],'nesw-resize':['size_bdiag','ne-resize','sw-resize','top_right_corner','bottom_left_corner'], 'not-allowed':['forbidden','no-drop','crossed_circle'], 'grab':['openhand','5aca4d189052212118709018842178c0'], 'grabbing':['closedhand','dnd-move','208530c400c041818281048008011002'],'help':['question_arrow','whats_this']}

def cursor_bytes(frames):
    toc=[];chunks=[];offset=16+12*len(frames)
    for size,hot,delay,image in frames:
        # Xcursor stores premultiplied little-endian ARGB pixels.
        data=image.convert('RGBa').tobytes('raw','BGRa')
        chunk=struct.pack('<9I',36,0xfffd0002,size,1,image.width,image.height,*hot,delay)+data
        toc.append(struct.pack('<3I',0xfffd0002,size,offset));chunks.append(chunk);offset+=len(chunk)
    return struct.pack('<4I',0x72756358,16,0x10000,len(frames))+b''.join(toc)+b''.join(chunks)

def build():
    (OUT/'cursors').mkdir(parents=True,exist_ok=True);SRC.mkdir(exist_ok=True)
    (OUT/'index.theme').write_text('[Icon Theme]\nName=Gooba Cursors\nComment=Soft rounded droplet cursors\nInherits=Adwaita\n')
    for name,(path,hot) in PATHS.items():
        frames=[]
        for frame in range(12 if name=='wait' else 1):
            import math
            squash=math.sin(frame*math.tau/12)*.12 if name=='wait' else 0
            filled=name in ('left_ptr','hand2','grab','grabbing','help','wait')
            body=f'<path d="{path}" stroke-linejoin="round" stroke-linecap="round" '
            geometry=body+'fill="none" stroke="#f5f5f7" stroke-width="4.6"/>'+body+f'fill="{"#f5f5f7" if filled else "none"}" stroke="#252630" stroke-width="2.6"/>'
            if name in ('left_ptr','hand2','grab','grabbing','wait'):
                eyes='M10 13 V14.2 M15 16 V17.2' if name=='left_ptr' else 'M16 23 V24.5 M23 23 V24.5' if name in ('hand2','grab','grabbing') else 'M11 21 H14 M20 21 H23' if frame in (8,9) else 'M12 20 V22 M22 20 V22'
                geometry+=f'<path d="{eyes}" stroke="#252630" stroke-width="1.8" stroke-linecap="round"/>'
                if name=='wait':geometry+='<path d="M15 25 Q17 27 19 25" fill="none" stroke="#252630" stroke-width="1.3" stroke-linecap="round"/>'

            if name=='help':geometry+='<text x="24" y="11" font-size="12" font-weight="bold" fill="#252630" stroke="#f5f5f7" stroke-width=".4">?</text>'
            svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36"><g transform="translate(18 28) scale({1+squash} {1-squash}) translate(-18 -28)">{geometry}</g></svg>'
            (SRC/(name+('-'+str(frame) if name=='wait' else '')+'.svg')).write_text(svg)
            for size in (16,24,32,48,64,96,128):
                raw=subprocess.run(['rsvg-convert','-w',str(size*4),'-h',str(size*4)],input=svg.encode(),capture_output=True,check=True).stdout
                image=Image.open(io.BytesIO(raw)).convert('RGBA').resize((size,size),Image.Resampling.LANCZOS)
                frames.append((size,tuple(round(v*size/36) for v in hot),90 if name=='wait' else 0,image))
        (OUT/'cursors'/name).write_bytes(cursor_bytes(frames))
        for alias in ALIASES.get(name,[]):
            target=OUT/'cursors'/alias
            if not target.exists():target.symlink_to(name)
if __name__=='__main__':build()
