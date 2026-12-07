import asyncio,json,os,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class ServiceIntegration(unittest.IsolatedAsyncioTestCase):
 async def test_bridge_settings(self):
  with tempfile.TemporaryDirectory() as d:
   env=dict(os.environ,XDG_CONFIG_HOME=d+'/config',XDG_CACHE_HOME=d+'/cache',XDG_RUNTIME_DIR=d+'/run',XDG_DATA_HOME=d+'/data',XDG_DATA_DIRS=d+'/empty')
   env.pop('HYPRLAND_INSTANCE_SIGNATURE',None);env.pop('WAYLAND_DISPLAY',None)
   Path(env['XDG_RUNTIME_DIR']).mkdir()
   p=await asyncio.create_subprocess_exec(sys.executable,str(ROOT/'backend/service.py'),'--stdio-only',stdin=asyncio.subprocess.PIPE,stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE,env=env)
   async def wait_for(key):
    for _ in range(30):
     m=json.loads(await asyncio.wait_for(p.stdout.readline(),5))
     if key in m:return m
    self.fail('No '+key+' response')
   try:
    self.assertEqual((await wait_for('config'))['config']['version'],1)
    p.stdin.write(b'{"op":"set","key":"island.width","value":880}\n');await p.stdin.drain()
    self.assertEqual((await wait_for('config'))['config']['island']['width'],880)
    p.stdin.write(b'{"op":"set","key":"island.width","value":-99}\n');await p.stdin.drain()
    res=await wait_for('settingResult')
    while res['settingResult']['saved']: res=await wait_for('settingResult')
    self.assertTrue(res['settingResult']['error'])
    self.assertEqual(json.loads((Path(d)/'config/gooba-shell/settings.json').read_text())['island']['width'],880)
   finally:
    p.stdin.close();await asyncio.wait_for(p.wait(),5)
   self.assertEqual(p.returncode,0);self.assertFalse(Path(d+'/run/obsidian-isle/control.sock').exists())
 async def test_control_socket(self):
  import socket
  try: sock=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM);sock.close()
  except PermissionError:self.skipTest('This runtime prohibits Unix-domain server sockets; test on target desktop')
  with tempfile.TemporaryDirectory() as d:
   env=dict(os.environ,XDG_CONFIG_HOME=d+'/config',XDG_CACHE_HOME=d+'/cache',XDG_RUNTIME_DIR=d+'/run')
   env.pop('HYPRLAND_INSTANCE_SIGNATURE',None);env.pop('WAYLAND_DISPLAY',None)
   p=await asyncio.create_subprocess_exec(sys.executable,str(ROOT/'backend/service.py'),stdin=asyncio.subprocess.PIPE,stdout=asyncio.subprocess.DEVNULL,stderr=asyncio.subprocess.PIPE,env=env)
   try:
    path=Path(d)/'run/obsidian-isle/control.sock'
    for _ in range(50):
     if path.exists():break
     await asyncio.sleep(.02)
    reader,writer=await asyncio.open_unix_connection(str(path));writer.write(b'{"op":"doctor"}\n');await writer.drain()
    result=json.loads(await asyncio.wait_for(reader.readline(),5));self.assertTrue(result['ok']);self.assertIn('players',result['data']);writer.close();await writer.wait_closed()
   finally:p.stdin.close();await asyncio.wait_for(p.wait(),5)
if __name__=='__main__':unittest.main()
