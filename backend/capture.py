"""Freeze the visible desktop and crop its snapshot in logical coordinates."""
import json
import math
import os
from pathlib import Path
import re
import subprocess
import time
from PIL import Image


def crop_snapshot(snapshot, destination, geometry, origin):
    match=re.fullmatch(r'(-?\d+),(-?\d+) (\d+)x(\d+)',geometry)
    if not match:raise ValueError('Invalid capture selection')
    x,y,w,h=map(int,match.groups());x-=origin[0];y-=origin[1]
    with Image.open(snapshot) as image:
        if w<1 or h<1 or x<0 or y<0 or x+w>image.width or y+h>image.height:
            raise ValueError('Selection is outside the captured desktop')
        image.crop((x,y,x+w,y+h)).save(destination)


def frozen_region(folder, root, accent):
    monitors=json.loads(subprocess.check_output(['hyprctl','-j','monitors'],text=True,timeout=5))
    if not monitors:raise RuntimeError('No connected monitors')
    origin=(math.floor(min(m['x'] for m in monitors)),math.floor(min(m['y'] for m in monitors)))
    snapshot=folder/'desktop.ppm';ready=folder/'ready';result=folder/'selected.png'
    # PPM avoids full-desktop PNG compression and decoding before selection.
    subprocess.run(['grim','-s','1','-t','ppm',str(snapshot)],check=True,capture_output=True,timeout=30)
    payload={'monitors':monitors,'x':origin[0],'y':origin[1],'image':snapshot.as_uri(),'ready':str(ready)}
    ipc=['quickshell','ipc','-p',str(root/'shell.qml'),'call','capture']
    warm=False;overlay=None;log=None
    try:
        try:
            warm=subprocess.run(ipc+['show',json.dumps(payload)],capture_output=True,timeout=.5).returncode==0
        except (OSError,subprocess.TimeoutExpired):pass
        if not warm:
            env=dict(os.environ,ISLE_CAPTURE_MONITORS=json.dumps(monitors),ISLE_CAPTURE_X=str(origin[0]),ISLE_CAPTURE_Y=str(origin[1]),ISLE_CAPTURE_IMAGE=snapshot.as_uri(),ISLE_CAPTURE_READY=str(ready))
            log=(folder/'overlay.log').open('w')
            overlay=subprocess.Popen(['quickshell','-p',str(root/'capture.qml')],env=env,stdout=log,stderr=log)
        deadline=time.monotonic()+8
        while not ready.exists():
            if (overlay and overlay.poll() is not None) or time.monotonic()>deadline:
                raise RuntimeError('Could not display the frozen desktop')
            time.sleep(.01)
        selection=subprocess.run(['slurp','-d','-c',accent+'ff','-b','#10101888','-w','2'],capture_output=True,text=True,timeout=120)
        if selection.returncode or not selection.stdout.strip():
            if selection.stderr.strip() and 'cancel' not in selection.stderr.lower():raise RuntimeError(selection.stderr.strip())
            return None
        crop_snapshot(snapshot,result,selection.stdout.strip(),origin)
        return result
    finally:
        if warm:
            try:subprocess.run(ipc+['hide'],capture_output=True,timeout=1)
            except (OSError,subprocess.TimeoutExpired):pass
        if overlay and overlay.poll() is None:
            overlay.terminate()
            try:overlay.wait(timeout=3)
            except subprocess.TimeoutExpired:overlay.kill();overlay.wait()
        if log:log.close()
