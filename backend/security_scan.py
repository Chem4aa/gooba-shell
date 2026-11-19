#!/usr/bin/env python3
"""Manual, read-only security checks. No daemon, network checks or fixes by default."""
import argparse,json,os,resource,shutil,stat,subprocess,time,signal,ctypes,selectors,re
from pathlib import Path

LIMIT=200
class Report:
 def __init__(self,kind):self.data={'kind':kind,'started':time.time(),'findings':[],'coverage':[],'omitted':0}
 def add(self,severity,title,evidence,advice=''):
  if len(self.data['findings'])>=LIMIT:self.data['omitted']+=1;return
  self.data['findings'].append({'severity':severity,'title':title,'evidence':str(evidence)[:3000],'advice':advice})

def command(args,timeout=20):
 p=subprocess.Popen(args,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,env=dict(os.environ,LC_ALL='C'))
 chunks=[];size=0;deadline=time.monotonic()+timeout
 try:
  with selectors.DefaultSelector() as poll:
   poll.register(p.stdout,selectors.EVENT_READ)
   while True:
    if time.monotonic()>deadline:raise ValueError('Check timed out; result is incomplete')
    if not poll.select(min(1,max(0,deadline-time.monotonic()))):continue
    raw=os.read(p.stdout.fileno(),8192)
    if not raw:break
    size+=len(raw)
    if size>512*1024:raise ValueError('Tool output exceeded the report limit; result is incomplete')
    chunks.append(raw)
  return p.wait(timeout=max(.1,deadline-time.monotonic())),b''.join(chunks).decode(errors='replace')
 finally:
  if p.poll() is None:p.kill();p.wait()
  p.stdout.close()

def local_checks(r,home=None,proc=Path('/proc'),sys=Path('/sys')):
 home=Path(home or Path.home());r.data['coverage']=['Selected kernel protections','CPU vulnerability mitigations','SSH and shell-startup permissions','Listening sockets (inventory only)']
 for key,acceptable in [('kernel/randomize_va_space',lambda n:n==2),('kernel/dmesg_restrict',lambda n:n==1),('fs/protected_hardlinks',lambda n:n==1),('fs/protected_symlinks',lambda n:n==1),('kernel/kptr_restrict',lambda n:n>=1)]:
  try:
   value=int((proc/'sys'/key).read_text());ok=acceptable(value)
   r.add('pass' if ok else 'review',key.replace('/','.'),f'Current value: {value}','Review this kernel hardening setting against your workload before changing it.' if not ok else '')
  except (OSError,ValueError):r.add('unknown',key,'Not readable; not assessed.')
 files=[home,home/'.ssh',home/'.ssh/authorized_keys',home/'.zshrc',home/'.bashrc']
 try:files+=list((home/'.ssh').glob('id_*'))
 except OSError:pass
 for p in files:
  if p.suffix=='.pub' or not p.exists():continue
  try:
   info=p.stat();mode=stat.S_IMODE(info.st_mode);private=p.parent==home/'.ssh' and p.name.startswith('id_')
   unsafe=bool(mode & (0o077 if private else 0o022))
   r.add('review' if unsafe else 'pass','File permissions',f'{p}: {mode:04o}', 'Restrict other-user access to private keys; remove unintended group/world write permissions. No changes were made.' if unsafe else '')
  except OSError:r.add('unknown','File permissions',f'{p}: not readable')
 folder=sys/'devices/system/cpu/vulnerabilities'
 try:items=sorted(folder.iterdir())
 except OSError:items=[]
 if not items:r.add('unknown','CPU mitigations','Kernel vulnerability status is unavailable.')
 for p in items:
  try:
   value=p.read_text().strip();r.add('review' if 'vulnerable' in value.lower() else 'pass' if value.startswith(('Not affected','Mitigation')) else 'unknown',p.name,value,'Review kernel/firmware updates and the CPU vendor advisory.' if 'vulnerable' in value.lower() else '')
  except OSError:r.add('unknown',p.name,'Not readable')
 if shutil.which('ss'):
  code,text=command(['ss','-H','-lntu']);available=code==0 and not any(v in text.lower() for v in ('operation not permitted','permission denied','cannot open'));r.add('info' if available else 'unknown','Listening TCP/UDP sockets',text.strip() or 'No listening sockets reported.','A listener is not evidence of malware; review whether exposed services are intentional. Firewall effectiveness was not assessed.')
 else:r.add('unknown','Listening sockets','ss is not installed.')
 r.add('info','Scope','This check does not verify firewall rules, Secure Boot, disk encryption, remote exploitability or every startup entry. No root access requested.')

def clam_command(target):
 p=Path(target).expanduser().resolve(strict=True)
 if not (p.is_file() or p.is_dir()):raise ValueError('Choose a regular file or directory')
 if p==Path('/') or any(p==v or v in p.parents for v in map(Path,['/proc','/sys','/dev'])):raise ValueError('Choose a data folder, not the root or a virtual filesystem')
 return ['clamscan','--recursive','--infected','--stdout','--cross-fs=no','--follow-dir-symlinks=0','--follow-file-symlinks=0','--max-filesize=64M','--max-scansize=256M','--max-recursion=12','--max-dir-recursion=24','--max-scantime=10000','--alert-exceeds-max=yes','--alert-encrypted=yes','--',str(p)]

def parse_clam(r,code,text):
 for line in text.splitlines():
  if line.endswith(' FOUND'):
   uncertain='Heuristics.Limits.Exceeded' in line or 'Heuristics.Encrypted' in line
   r.add('incomplete' if uncertain else 'detection','Unscanned content' if uncertain else 'Scanner detection',line,'Review this file; detections can be false positives. Nothing was removed or quarantined.' if not uncertain else 'Size, time, archive or encryption limits prevented complete inspection.')
  elif 'ERROR' in line or 'WARNING' in line:r.add('incomplete','Scanner coverage warning',line)
 r.add('info','Scanner summary',text[text.rfind('----------- SCAN SUMMARY'):][-3000:] if 'SCAN SUMMARY' in text else 'No summary returned.')
 if code not in (0,1):r.add('incomplete','Scanner failed',f'ClamAV exit code {code}; do not interpret this as a clean scan.')
 if code==0:r.add('info','No signature detections reported','This is not proof of safety. Encrypted, inaccessible, oversized, deep/nested or unsupported content may not have been inspected.')

def malware(r,target):
 r.data['coverage']=['ClamAV signature scan of the selected path only; no uploads','64 MiB/file, 256 MiB/container, 10 seconds/file, 24 directory levels; no symlink/filesystem traversal']
 if not shutil.which('clamscan'):r.add('unknown','ClamAV unavailable','Install the optional clamav package and its signatures to enable file scanning.');return
 code,version=command(['clamscan','--version']);r.add('info','Scanner and definitions',version.strip())
 # Default database timestamps are supporting evidence, not a guarantee of freshness.
 daily=[p for p in Path('/var/lib/clamav').glob('daily.*') if p.suffix in ('.cvd','.cld')]
 if daily:
  age=(time.time()-max(p.stat().st_mtime for p in daily))/86400
  r.add('review' if age>7 else 'info','Signature freshness',f'Default daily database file age: {age:.1f} days. Custom database paths may differ.','Use your existing ClamAV update workflow if definitions are stale; this panel never starts an updater.')
 else:r.add('unknown','Signature freshness','Default daily database not found; check scanner configuration.')
 args=clam_command(target);code,text=command(args,timeout=840);parse_clam(r,code,text)

def packages(r):
 r.data['coverage']=['Arch advisory matching for installed packages using arch-audit','Explicit online request to the configured Arch security tracker; no automatic package upgrades']
 if not shutil.which('arch-audit'):r.add('unknown','Package audit unavailable','Install optional arch-audit to match Arch advisories.');return
 code,text=command(['arch-audit','--color','never','--format','%n\t%s\t%c\t%v'],timeout=50)
 lines=[line.split('\t') for line in text.splitlines() if line.strip()]
 valid=all(len(row)==4 and re.fullmatch(r'[a-zA-Z0-9@._+:-]+',row[0]) and row[1].lower() in ('critical','high','medium','low','unknown') for row in lines)
 if code not in (0,1) or not valid or (code!=0 and not lines):r.add('unknown','Package audit failed',text or 'No usable advisory result');return
 if lines:
  for package,severity,cves,fixed in lines:r.add('review','Package advisory: '+package,f'Severity: {severity} · CVEs: {cves} · fixed version: {fixed}','Review the advisory and available updates. An affected package match does not prove exploitability.')
 else:r.add('info','No advisories reported','This only covers advisories present in the configured tracker. AUR, Flatpak, pip, containers and manually installed software are outside this check.')
 r.add('unknown','Advisory coverage and freshness','Tracker completeness/freshness is not independently verified. No matches must not be read as no vulnerabilities.')

def scan(kind,target=''):
 start=time.monotonic();r=Report(kind)
 try:
  if kind=='local':local_checks(r)
  elif kind=='files':malware(r,target)
  elif kind=='packages':packages(r)
  else:raise ValueError('Unknown scan type')
 except (OSError,ValueError,subprocess.TimeoutExpired) as error:r.add('incomplete','Check could not finish',str(error))
 own=resource.getrusage(resource.RUSAGE_SELF);child=resource.getrusage(resource.RUSAGE_CHILDREN)
 r.data.update(finished=time.time(),duration=time.monotonic()-start,cpuSeconds=own.ru_utime+own.ru_stime+child.ru_utime+child.ru_stime,peakProcessMiB=max(own.ru_maxrss,child.ru_maxrss)/1024)
 return r.data
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('kind',choices=['local','files','packages']);p.add_argument('--path',default='');p.add_argument('--supervised',action='store_true');a=p.parse_args()
 os.nice(10)
 if a.supervised:
  parent=os.getppid()
  signal.signal(signal.SIGTERM,lambda *_:os.killpg(os.getpgrp(),signal.SIGKILL))
  ctypes.CDLL(None).prctl(1,signal.SIGTERM,0,0,0)
  if parent==1 or os.getppid()!=parent:os.killpg(os.getpgrp(),signal.SIGKILL)
 print(json.dumps(scan(a.kind,a.path)))
