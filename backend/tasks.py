"""Process sampling and graceful termination with PID-reuse protection."""
import os
from pathlib import Path
import signal
import time


PAGE_SIZE=os.sysconf('SC_PAGE_SIZE')
CLK_TCK=os.sysconf('SC_CLK_TCK')


def read_process(folder):
    raw=(folder/'stat').read_text()
    left=raw.index('('); right=raw.rindex(')')
    fields=raw[right+2:].split()
    return {'pid':int(raw[:left].strip()), 'name':raw[left+1:right], 'state':fields[0],
            'ppid':int(fields[1]), 'ticks':int(fields[11])+int(fields[12]),
            'start':fields[19], 'memory':int(fields[21])*PAGE_SIZE,
            'uid':folder.stat().st_uid}


class TaskMonitor:
    def __init__(self, root=Path('/proc')):
        self.root=Path(root);self.previous={};self.last=None

    def protected(self):
        result={1,os.getpid()}; pid=os.getpid()
        while pid>1:
            try: pid=read_process(self.root/str(pid))['ppid']
            except (OSError,ValueError,IndexError):break
            if pid in result:break
            result.add(pid)
        return result

    def sample(self):
        now=time.monotonic();elapsed=now-self.last if self.last else 0
        rows=[];current={};protected=self.protected();hz=CLK_TCK;uid=os.getuid()
        for folder in self.root.iterdir():
            if not folder.name.isdigit():continue
            try: row=read_process(folder)
            except (OSError,ValueError,IndexError):continue
            identity=(row['pid'],row['start']);ticks=row.pop('ticks')
            row['cpu']=round(max(0,ticks-self.previous.get(identity,ticks))/hz/elapsed*100,1) if elapsed else None
            row['canEnd']=row['uid']==uid and row['pid'] not in protected
            current[identity]=ticks;rows.append(row)
        self.previous=current;self.last=now
        return sorted(rows,key=lambda r: (-(r['cpu'] or 0),-r['memory'],r['pid']))

    def terminate(self,pid,start):
        pid=int(pid)
        if pid in self.protected():raise ValueError('This shell or a protected process cannot be ended here')
        # Pin the kernel process object before checking its start time. A reused PID
        # can never cause the signal to reach a different process.
        fd=os.pidfd_open(pid)
        try:
            row=read_process(self.root/str(pid))
            if row['start']!=str(start):raise ValueError('Process changed; refresh the task list')
            if row['uid']!=os.getuid():raise ValueError('Only your own processes can be ended')
            signal.pidfd_send_signal(fd,signal.SIGTERM)
        finally:os.close(fd)
