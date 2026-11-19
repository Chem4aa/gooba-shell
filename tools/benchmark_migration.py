#!/usr/bin/env python3
"""Repeatable isolated microbenchmarks; not a live compositor/GPU benchmark."""
import json,statistics,sys,tempfile,time
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from apps import applications,_metadata
from file_manager import Files
from tasks import TaskMonitor

def bench(fn,n=15):
 samples=[]
 for _ in range(n):
  start=time.perf_counter();fn();samples.append((time.perf_counter()-start)*1000)
 return {'median_ms':round(statistics.median(samples),3),'max_ms':round(max(samples),3),'samples':n}

def main():
 result={'python':sys.version.split()[0],'scope':'isolated filesystem / no compositor or GPU',
 'source':{folder:{'files':len(list((ROOT/folder).glob(pattern))),'lines':sum(len(p.read_text().splitlines()) for p in (ROOT/folder).glob(pattern))} for folder,pattern in [('backend','*.py'),('ui','*.qml')]}}
 _metadata.cache_clear();start=time.perf_counter();apps=applications();result['application_scan_cold_ms']=round((time.perf_counter()-start)*1000,3);result['applications']=len(apps);result['application_scan_warm']=bench(applications)
 with tempfile.TemporaryDirectory() as d:
  base=Path(d);folder=base/'folder';folder.mkdir()
  for i in range(1000):(folder/f'file-{i:04d}.txt').write_text('small document\n')
  files=Files(base/'config');msg={'uri':folder.as_uri(),'hidden':True};first=files.list(msg)
  result['list_1000_files']=bench(lambda:files.list(msg));result['json_1000_files']=bench(lambda:json.dumps(first))
  result['full_listing_bytes']=len(json.dumps(first).encode());msg['signature']=first['signature'];result['unchanged_listing_bytes']=len(json.dumps(files.list(msg)).encode())
  proc=base/'proc';proc.mkdir()
  for i in range(10000,11000):
   entry=proc/str(i);entry.mkdir();fields=['0']*22;fields[0]='S';fields[1]='1';fields[11]='100';fields[12]='20';fields[19]=str(i);fields[21]='1000';(entry/'stat').write_text(str(i)+' (synthetic process) '+' '.join(fields))
  sampler=TaskMonitor(proc);result['sample_1000_processes']=bench(sampler.sample)
 print(json.dumps(result,indent=2))
if __name__=='__main__':main()
