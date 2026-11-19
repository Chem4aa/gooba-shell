"""Folder-based wallpaper catalog with reusable, bounded thumbnails."""
import hashlib
from pathlib import Path
from PIL import Image, ImageOps
from wallpaper import VIDEO
IMAGES={'.png','.jpg','.jpeg','.webp','.bmp'}

def list_wallpapers(folder):
    path=Path(folder).expanduser().resolve()
    if not path.is_dir():raise ValueError('Wallpaper folder does not exist: '+str(path))
    files=sorted((p for p in path.iterdir() if p.is_file() and p.suffix.lower() in IMAGES|VIDEO),key=lambda p:p.name.casefold())
    return path,files

def thumbnail(source, original, cache):
    stat=original.stat();key=hashlib.sha256(f'{original}:{stat.st_mtime_ns}:{stat.st_size}'.encode()).hexdigest()[:24]
    target=cache/'thumbnails'/(key+'.jpg');target.parent.mkdir(parents=True,exist_ok=True)
    if not target.exists():
        with Image.open(source) as image:
            image=ImageOps.exif_transpose(image).convert('RGB');image.thumbnail((480,300));image.save(target,quality=85)
    return target.as_uri()
