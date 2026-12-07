#!/usr/bin/env python3
"""Build the two assets expected by the Gooba Shell updater; never publishes."""
import argparse,hashlib,sys,tarfile,tempfile,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from updates import version,unpack

def build(tag,output):
 if version(tag)[-1]!=1:raise ValueError('Publish a stable version, such as v0.1.0')
 output=Path(output);output.mkdir(parents=True,exist_ok=True)
 archive=output/('gooba-shell-'+tag+'.tar.gz')
 if archive.exists():raise ValueError('Output archive already exists')
 with tempfile.TemporaryDirectory(prefix='gooba-package-') as d:
  stage=Path(d)/'gooba-shell';stage.mkdir()
  for name in ('backend','bin','ui','files','assets','wallpapers','config','greeter','tools','tests'):
   source=ROOT/name
   if source.is_dir():shutil.copytree(source,stage/name,symlinks=True,ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
  for name in ('shell.qml','files.qml','media.qml','capture.qml','install.py','install.sh','dependencies.sh','LICENSE','README.md','CHANGELOG.md'):
   if (ROOT/name).is_file():shutil.copy2(ROOT/name,stage/name)
  shutil.copytree(ROOT/'docs',stage/'docs',ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
  (stage/'VERSION').write_text(tag.removeprefix('v')+'\n')
  with tarfile.open(archive,'w:gz',dereference=False) as tar:tar.add(stage,arcname='gooba-shell')
  try:unpack(archive,Path(d)/'validation',tag)
  except Exception:archive.unlink();raise
 digest=hashlib.sha256(archive.read_bytes()).hexdigest()
 archive.with_name(archive.name+'.sha256').write_text(digest+'  '+archive.name+'\n')
 return archive
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--version',required=True);p.add_argument('--output',type=Path,required=True);a=p.parse_args();print(build(a.version,a.output))
