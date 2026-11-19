"""Render quick annotations onto a new PNG; retain the original capture."""
import math
from pathlib import Path
from datetime import datetime
from PIL import Image,ImageDraw,ImageFont,ImageColor

def screenshot_info(path):
    path=Path(path).expanduser().resolve()
    if path.suffix.lower()!='.png':raise ValueError('Choose a PNG screenshot')
    with Image.open(path) as image:
        if image.format!='PNG':raise ValueError('Invalid PNG screenshot')
        width,height=image.size
    return {'path':str(path),'url':path.as_uri(),'width':width,'height':height}

def save_annotations(path, strokes):
    info=screenshot_info(path)
    if not isinstance(strokes,list) or len(strokes)>1000:raise ValueError('Too many annotations')
    with Image.open(info['path']) as original:image=original.convert('RGBA')
    draw=ImageDraw.Draw(image);w,h=image.size
    for s in strokes:
        points=s.get('points',[])
        if not points or len(points)>10000:continue
        xy=[(max(0,min(1,float(p['x'])))*w,max(0,min(1,float(p['y'])))*h) for p in points]
        color=s.get('color','#ff5252');width=max(1,min(80,int(s.get('width',6))));tool=s.get('tool')
        a,b=xy[0],xy[-1]
        if tool=='highlighter':
            layer=Image.new('RGBA',image.size,(0,0,0,0));marker=ImageDraw.Draw(layer)
            rgba=ImageColor.getrgb(color)[:3]+(77,)
            if len(xy)>1:marker.line(xy,fill=rgba,width=width,joint='curve')
            for x,y in (a,b):marker.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=rgba)
            image=Image.alpha_composite(image,layer);draw=ImageDraw.Draw(image)
        elif tool=='pen':
            if len(xy)>1:draw.line(xy,fill=color,width=width,joint='curve')
            for x,y in (a,b):draw.ellipse((x-width/2,y-width/2,x+width/2,y+width/2),fill=color)
        elif tool=='rectangle':draw.rectangle((min(a[0],b[0]),min(a[1],b[1]),max(a[0],b[0]),max(a[1],b[1])),outline=color,width=width)
        elif tool=='arrow':
            draw.line((a,b),fill=color,width=width)
            angle=math.atan2(b[1]-a[1],b[0]-a[0]);size=max(18,width*4)
            for offset in (-.5,.5):draw.line((b,(b[0]-size*math.cos(angle+offset),b[1]-size*math.sin(angle+offset))),fill=color,width=width)
        elif tool=='text':
            font=ImageFont.truetype('/usr/share/fonts/TTF/DejaVuSans.ttf',max(16,width*5))
            draw.text(a,str(s.get('text',''))[:500],font=font,fill=color,anchor='lt')
    target=Path(info['path']).with_name(Path(info['path']).stem+'-annotated-'+datetime.now().strftime('%H%M%S-%f')+'.png')
    image.save(target)
    return target
