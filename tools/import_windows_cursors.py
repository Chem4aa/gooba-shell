#!/usr/bin/env python3
"""Convert a folder of Windows .cur/.ani files; preserve the original artwork."""
import argparse,json,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from windows_cursors import import_theme
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('folder',type=Path)
args=parser.parse_args()
try:
    result=import_theme(args.folder.expanduser())
    if result is None:parser.error('No recognized Windows cursor files, or folder already contains a native cursor theme')
    print(json.dumps(result,indent=2))
except (OSError,ValueError) as error:parser.exit(1,str(error)+'\n')
