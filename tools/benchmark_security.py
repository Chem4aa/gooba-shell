#!/usr/bin/env python3
"""Explicit manual benchmark: offline checks plus a tiny, benign AV test corpus."""
import json,subprocess,sys,tempfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def run(kind,path=''):
 start=time.perf_counter()
 p=subprocess.run([sys.executable,str(ROOT/'backend/security_scan.py'),kind,'--path',path],capture_output=True,text=True,timeout=900,check=True)
 r=json.loads(p.stdout)
 return {'kind':kind,'wallSecondsIncludingStartup':time.perf_counter()-start,'cpuSeconds':r['cpuSeconds'],'peakProcessMiB':r['peakProcessMiB'],'findings':r['findings']}
if __name__=='__main__':
 results={'local':[run('local') for _ in range(5)]}
 with tempfile.TemporaryDirectory(prefix='gooba-security-test-') as d:
  corpus=Path(d);(corpus/'ordinary.txt').write_text('Ordinary benchmark document.\n'*100)
  # Standard inert EICAR antivirus test string, not executable malware.
  eicar=b'X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
  (corpus/'antivirus-test.txt').write_bytes(eicar)
  results['files']=run('files',d)
 results['notes']=['Manual invocation only; no online advisory scan run.','File corpus: 2 small files including the harmless standard EICAR test.','PeakProcessMiB is the largest individual worker/child RSS, not aggregate memory.','No idle scanner process is started; GUI shares the existing shell process.','Signature freshness and sandbox limitations are retained in findings.']
 destination=ROOT/'docs/security-benchmark.json';destination.write_text(json.dumps(results,indent=2)+'\n')
 print(json.dumps({'localWallSeconds':[r['wallSecondsIncludingStartup'] for r in results['local']],'filesWallSeconds':results['files']['wallSecondsIncludingStartup'],'filesPeakProcessMiB':results['files']['peakProcessMiB'],'fileFindings':results['files']['findings']},indent=2))
