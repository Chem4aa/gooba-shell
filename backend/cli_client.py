#!/usr/bin/env python3
"""Gooba Shell terminal client & live debugger (gooba-ctl / islectl).

Communicates directly with the running Gooba Shell backend service over
$XDG_RUNTIME_DIR/obsidian-isle/control.sock to trigger every shell action,
inspect live state/configuration/palette, and stream real-time backend->UI events.
"""
import argparse
import datetime
import json
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

PANELS = (
    'home', 'tasks', 'usage', 'wallpaper', 'notifications', 'session',
    'search', 'sound', 'devices', 'notepad', 'gamebar', 'specials',
    'weather', 'calendar', 'settings',
)
ROLES = ('browser', 'fileExplorer', 'terminal', 'notepad')
POWER_ACTIONS = ('suspend', 'hibernate', 'reboot', 'poweroff', 'logout')


def default_socket():
    runtime = Path(os.environ.get('XDG_RUNTIME_DIR', f'/tmp/obsidian-isle-{os.getuid()}'))
    return runtime / 'obsidian-isle/control.sock'


def config_dir():
    return Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'gooba-shell'


class Palette:
    def __init__(self, enabled):
        self.on = enabled

    def _w(self, code, text):
        return f'\033[{code}m{text}\033[0m' if self.on else str(text)

    def bold(self, t): return self._w('1', t)
    def dim(self, t): return self._w('2', t)
    def cyan(self, t): return self._w('36', t)
    def green(self, t): return self._w('32', t)
    def yellow(self, t): return self._w('33', t)
    def red(self, t): return self._w('31', t)
    def magenta(self, t): return self._w('35', t)


def parse_scalar(text):
    """Parse CLI setting values into bool/int/float/JSON/str cleanly."""
    low = text.strip().lower()
    if low == 'true':
        return True
    if low == 'false':
        return False
    if low == 'null':
        return None
    if text.startswith(('[', '{', '"')):
        try:
            return json.loads(text)
        except json.JSONDecodeError:
            pass
    try:
        if '.' in text:
            return float(text)
        return int(text)
    except ValueError:
        return text


def send_request(sock_path, msg, timeout=30.0):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(timeout)
            s.connect(str(sock_path))
            s.sendall((json.dumps(msg, ensure_ascii=False) + '\n').encode('utf-8'))
            with s.makefile('r', encoding='utf-8') as f:
                raw = f.readline()
    except FileNotFoundError:
        raise RuntimeError(f'Gooba Shell control socket not found at {sock_path}. Is the shell running? (Start with: isle)')
    except ConnectionRefusedError:
        raise RuntimeError(f'Could not connect to {sock_path}. The backend service may be restarting or stopped.')
    except socket.timeout:
        raise RuntimeError(f'Timed out waiting for response from {sock_path} after {timeout:g}s.')
    if not raw:
        raise RuntimeError('Empty response from Gooba Shell service.')
    return json.loads(raw)


def stream_events(sock_path, filters=None, include_audio=False, raw_json=False, color=None):
    c = color or Palette(False)
    req = {'op': 'subscribe', 'filter': list(filters or []), 'includeAudioLevels': bool(include_audio)}
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(5.0)
            s.connect(str(sock_path))
            s.sendall((json.dumps(req, ensure_ascii=False) + '\n').encode('utf-8'))
            s.settimeout(None)
            with s.makefile('r', encoding='utf-8') as f:
                ack_line = f.readline()
                if not ack_line:
                    raise RuntimeError('Service closed subscription immediately.')
                ack = json.loads(ack_line)
                if not ack.get('ok'):
                    raise RuntimeError(ack.get('error') or 'Subscription rejected')
                if not raw_json:
                    fdesc = ', '.join(filters) if filters else 'all (excluding audioLevels)'
                    print(c.cyan(f'● Connected to {sock_path}') + c.dim(f' · filter: {fdesc} · Ctrl+C to stop'), file=sys.stderr)
                for line in f:
                    line = line.strip()
                    if not line:
                        continue
                    if raw_json:
                        print(line, flush=True)
                        continue
                    item = json.loads(line)
                    ts = datetime.datetime.fromtimestamp(item.get('ts', time.time())).strftime('%H:%M:%S.%f')[:-3]
                    ev = item.get('event', {})
                    if isinstance(ev, dict):
                        keys = ', '.join(ev.keys())
                        summary = json.dumps(ev, ensure_ascii=False)
                        if len(summary) > 220:
                            summary = summary[:217] + '...'
                        tag = c.red(keys) if 'error' in ev else c.green(keys)
                        print(f'{c.dim(ts)}  {tag}  {summary}', flush=True)
                    else:
                        print(f'{c.dim(ts)}  {ev}', flush=True)
    except KeyboardInterrupt:
        return 0
    except (FileNotFoundError, ConnectionRefusedError) as e:
        raise RuntimeError(f'Could not subscribe to {sock_path}: {e}')
    return 0


def print_json(obj):
    print(json.dumps(obj, indent=2, ensure_ascii=False))


def fmt_bytes(n):
    if not isinstance(n, (int, float)) or n < 0:
        return '—'
    for unit in ('B', 'KiB', 'MiB', 'GiB', 'TiB'):
        if n < 1024 or unit == 'TiB':
            return f'{n:.1f} {unit}' if unit != 'B' else f'{int(n)} B'
        n /= 1024.0
    return str(n)


def render_pretty(cmd, resp, data, c):
    if cmd == 'ping':
        d = data or {}
        print(f"{c.green('●')} Gooba Shell {c.bold('v' + str(d.get('version', '?')))}  "
              f"pid={d.get('pid')}  uptime={d.get('uptimeSec')}s  "
              f"compositor={'connected' if d.get('compositorConnected') else 'disconnected'}  "
              f"locked={d.get('locked')}  open={d.get('open')}")
        print(c.dim(f"  socket: {d.get('socket')} · subscribers: {d.get('subscribers', 0)}"))
        return

    if cmd == 'status':
        d = data or {}
        st = d.get('state') or {}
        cfg = d.get('config') or {}
        pal = d.get('palette') or {}
        theme = (cfg.get('appearance') or {}).get('theme', 'slime')
        print(c.bold(f"Gooba Shell v{d.get('version', '?')}") + c.dim(f" (pid {d.get('pid')}, up {d.get('uptimeSec')}s)"))
        print(f"  Theme:       {c.cyan(theme)}  (accent {pal.get('accent', '—')}, mode {pal.get('mode', 'dark')})")
        print(f"  Compositor:  {'connected' if d.get('compositorConnected') else c.red('disconnected')}  "
              f"monitors={len(st.get('monitors') or [])}  windows={len(st.get('windows') or [])}")
        print(f"  Session:     user={st.get('user', '—')}@{st.get('hostname', '—')}  "
              f"locked={d.get('locked')}  panelOpen={d.get('open')}")
        print(f"  Telemetry:   CPU {st.get('cpu', '—')}%  RAM {st.get('memory', '—')}%  "
              f"Disk {st.get('disk', '—')}%  Vol {round((st.get('volume') or 0) * 100)}%")
        media = st.get('media') or {}
        if media.get('title'):
            print(f"  Media:       {media.get('status', '')} — {media.get('title')} ({media.get('artist', '')})")
        gr = d.get('greeter') or {}
        if gr:
            print(f"  Greeter:     {gr.get('activeGreeter') or 'unknown'} (enabled={gr.get('enabled')})")
        up = d.get('updates') or {}
        if up:
            print(f"  Updates:     {up.get('status', '—')}")
        return

    if cmd == 'usage' and isinstance(data, dict) and 'usage' in data:
        u = data['usage'] or {}
        print(c.bold('Live Telemetry'))
        print(f"  CPU:   {c.cyan(str(u.get('cpu')) + '%')}  ({len(u.get('cores') or [])} cores)")
        print(f"  RAM:   {c.cyan(str(u.get('memory')) + '%')}  ({fmt_bytes(u.get('memoryUsed'))} / {fmt_bytes(u.get('memoryTotal'))}, avail {fmt_bytes(u.get('memoryAvailable'))})")
        print(f"  Swap:  {fmt_bytes(u.get('swapUsed'))} / {fmt_bytes(u.get('swapTotal'))}")
        for g in (u.get('gpuDetails') or []):
            temp = f" · {g['temperature']}°C" if g.get('temperature') is not None else ''
            print(f"  GPU:   {g.get('name')} — {c.cyan(str(g.get('usage')) + '%')}  VRAM {fmt_bytes(g.get('vramUsed'))}/{fmt_bytes(g.get('vramTotal'))}{temp}")
        return

    if cmd == 'tasks' and isinstance(data, dict) and 'tasks' in data:
        rows = data['tasks'] or []
        print(c.bold(f"{'PID':>7}  {'CPU%':>6}  {'RAM':>10}  NAME"))
        for r in rows[:25]:
            print(f"{r.get('pid', ''):>7}  {r.get('cpu', 0):>6.1f}  {fmt_bytes(r.get('memory', 0)):>10}  {r.get('name', '')}")
        if len(rows) > 25:
            print(c.dim(f"... {len(rows) - 25} more (use --json to inspect all)"))
        return

    if cmd == 'recent' and isinstance(data, list):
        if not data:
            print(c.dim('No recent events buffered yet.'))
            return
        for item in data:
            ts = datetime.datetime.fromtimestamp(item.get('ts', 0)).strftime('%H:%M:%S.%f')[:-3]
            ev = item.get('event', {})
            keys = ', '.join(ev.keys()) if isinstance(ev, dict) else type(ev).__name__
            summary = json.dumps(ev, ensure_ascii=False)
            if len(summary) > 160:
                summary = summary[:157] + '...'
            print(f"{c.dim(ts)}  {c.cyan(keys)}  {summary}")
        return

    if cmd == 'ops' and isinstance(data, dict) and 'ops' in data:
        ops = data['ops']
        print(c.bold(f"Supported Backend Operations ({len(ops)})"))
        cols = 4
        for i in range(0, len(ops), cols):
            print('  ' + ''.join(f'{name:<22}' for name in ops[i:i + cols]))
        return

    if cmd == 'config-catalog' and isinstance(data, list):
        cur_sec = None
        for row in data:
            sec = row.get('section', '')
            if sec != cur_sec:
                cur_sec = sec
                print(c.bold(f'\n[{sec}]'))
            val = json.dumps(row.get('value'), ensure_ascii=False)
            print(f"  {c.cyan(row.get('key', '')):<36} = {val}")
        return

    if cmd == 'doctor' and isinstance(data, dict):
        cmds = data.get('commands') or {}
        ok_n = sum(1 for v in cmds.values() if v)
        print(c.bold(f"Gooba Shell Doctor") + f"  (compositor={'ok' if data.get('compositorConnected') else 'disconnected'}, commands={ok_n}/{len(cmds)})")
        missing = [k for k, v in cmds.items() if not v]
        present = [k for k, v in cmds.items() if v]
        print(f"  Present: {c.green(', '.join(present))}")
        if missing:
            print(f"  Missing: {c.yellow(', '.join(missing))}")
        print(f"  Config:  {data.get('config')}")
        print(f"  Logs:    {data.get('logs')}")
        players = data.get('players') or {}
        if players:
            print(f"  Wallpapers: {json.dumps(players, ensure_ascii=False)}")
        return

    if data is not None and data != {}:
        print_json(data)
    else:
        ms = resp.get('durationMs')
        suffix = c.dim(f' ({ms} ms)') if ms is not None else ''
        print(c.green('✓ ok') + suffix)


def read_logs(target, lines=60, follow=False):
    n = str(max(1, int(lines)))
    if target == 'quickshell':
        app_shell = Path(__file__).resolve().parents[1] / 'shell.qml'
        cmd = ['quickshell', 'log', '--no-color', '-p', str(app_shell), '--tail', n]
        if follow:
            cmd.append('-f')
        try:
            return subprocess.call(cmd)
        except FileNotFoundError:
            raise RuntimeError('quickshell binary not found in PATH.')
        except KeyboardInterrupt:
            return 0

    candidates = []
    if target == 'greeter':
        candidates = [Path('/var/cache/gooba-greeter/greeter.log')]
    elif target == 'greeter-prev':
        candidates = [Path('/var/cache/gooba-greeter/greeter.prev.log')]
    elif target == 'wallpapers':
        candidates = sorted((config_dir() / 'cache').glob('wallpaper*.log'), key=lambda p: p.stat().st_mtime, reverse=True)
    path = next((p for p in candidates if p.is_file()), None)
    if not path:
        raise RuntimeError(f'No log file found for "{target}".')
    print(f'==> {path} <==', file=sys.stderr)
    cmd = ['tail', '-n', n]
    if follow:
        cmd.append('-f')
    cmd.append(str(path))
    try:
        return subprocess.call(cmd)
    except KeyboardInterrupt:
        return 0


def build_parser(prog_name):
    p = argparse.ArgumentParser(
        prog=prog_name,
        description='Gooba Shell terminal client & live debugger.',
        epilog='Examples:\n'
               '  gooba-ctl status                      Overview of live shell state\n'
               '  gooba-ctl open usage                  Open the Usage panel\n'
               '  gooba-ctl config set appearance.theme slime\n'
               '  gooba-ctl usage --json                Dump live CPU/RAM/GPU telemetry\n'
               '  gooba-ctl notify "Build" "All green"  Trigger a real shell notification\n'
               '  gooba-ctl events --filter state,error Stream live backend->UI events\n'
               '  gooba-ctl raw \'{"op":"usage"}\' --trace Send any raw backend JSON op',
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    p.add_argument('-j', '--json', action='store_true', help='Output raw JSON')
    p.add_argument('-t', '--trace', action='store_true', help='Print raw request, timing, and emitted backend events to stderr')
    p.add_argument('--timeout', type=float, default=30.0, help='Socket timeout in seconds (default: 30)')
    p.add_argument('--socket', type=Path, default=default_socket(), help='Control socket path')
    p.add_argument('--no-color', action='store_true', help='Disable ANSI colors')

    sub = p.add_subparsers(dest='cmd', required=True, metavar='<command>')

    # --- Debugging & Diagnostics ---
    sub.add_parser('ping', help='Verify service connectivity, PID, version, and uptime')
    sub.add_parser('doctor', help='Run dependency, compositor, and wallpaper diagnostics')
    sub.add_parser('status', help='Compact live overview of Gooba Shell')
    sp = sub.add_parser('state', help='Inspect full live snapshot or a specific section')
    sp.add_argument('section', nargs='?', default='', help='Optional section (state, palette, config, diagnostics, greeter, updates, security, replay, recording)')
    sp = sub.add_parser('events', help='Stream live backend->UI events in real time (Ctrl+C to stop)')
    sp.add_argument('--filter', default='', help='Comma-separated top-level event keys (e.g. state,usage,error)')
    sp.add_argument('--include-audio-levels', action='store_true', help='Include high-frequency CAVA audioLevels frames')
    sp.add_argument('--raw', action='store_true', help='Print raw newline-delimited JSON')
    sp = sub.add_parser('recent', help='Show recent buffered backend->UI events')
    sp.add_argument('-n', '--limit', type=int, default=25, help='Number of events (1-150)')
    sp.add_argument('--filter', default='', help='Comma-separated event keys')
    sub.add_parser('ops', help='List every backend operation supported by service.py')
    sp = sub.add_parser('logs', help='Inspect Quickshell, greeter, or wallpaper logs')
    sp.add_argument('target', nargs='?', default='quickshell', choices=['quickshell', 'greeter', 'greeter-prev', 'wallpapers'])
    sp.add_argument('-n', '--lines', type=int, default=60)
    sp.add_argument('-f', '--follow', action='store_true')

    # --- Raw / Legacy JSON ---
    for alias in ('raw', 'json'):
        sp = sub.add_parser(alias, help='Send a raw JSON command object directly to service.py')
        sp.add_argument('payload', help='JSON object string, e.g. \'{"op":"usage"}\'')
        sp.add_argument('--wait-ms', type=int, default=0, help='Wait up to N ms for async events (0-10000)')
        sp.add_argument('--expect-key', default='', help='Stop waiting early once this event key arrives')

    # --- UI & Panels ---
    sp = sub.add_parser('toggle', help='Toggle the Slime Island Home dashboard')
    sp.add_argument('--monitor', default='', help='Target monitor name')
    for alias in ('open', 'panel'):
        sp = sub.add_parser(alias, help=f'Open a shell panel ({", ".join(PANELS)})')
        sp.add_argument('name', nargs='?', default='home')
        sp.add_argument('--monitor', default='', help='Target monitor name')
    sub.add_parser('close', help='Collapse any open island panel or game bar')
    sp = sub.add_parser('search', help='Run Spotlight search / calculator query')
    sp.add_argument('query')
    sp = sub.add_parser('activate', help='Activate a search item (app, window, action, calculation)')
    sp.add_argument('kind', choices=['app', 'window', 'action', 'calculation'])
    sp.add_argument('id')
    sp = sub.add_parser('workspace', help='Switch to workspace number')
    sp.add_argument('number', type=int)
    sp.add_argument('--monitor', default='')
    sub.add_parser('restart', help='Gracefully restart the Gooba Shell daemon')

    # --- Config & Placement ---
    cfg = sub.add_parser('config', help='Read, modify, list, export, import, or reset settings')
    csub = cfg.add_subparsers(dest='action', required=True)
    sp = csub.add_parser('get', help='Get full config or a dotted setting key')
    sp.add_argument('key', nargs='?', default='')
    sp = csub.add_parser('set', help='Set a dotted setting key (auto-parses bool/number/JSON)')
    sp.add_argument('key')
    sp.add_argument('value')
    sp = csub.add_parser('list', help='List settings catalog (optionally filtered by section/key)')
    sp.add_argument('section', nargs='?', default='')
    sp = csub.add_parser('export', help='Export settings JSON to a file')
    sp.add_argument('file')
    sp = csub.add_parser('import', help='Import settings JSON from a file')
    sp.add_argument('file')
    csub.add_parser('reset', help='Reset all settings to defaults')

    sp = sub.add_parser('placement', help='Confirm or revert pending island placement changes')
    sp.add_argument('action', choices=['keep', 'revert'])
    # Legacy top-level aliases kept for backwards compatibility with islectl
    sub.add_parser('placement-revert', help='Revert pending island placement (legacy alias)')
    sp = sub.add_parser('export', help='Export settings JSON to file (legacy alias)')
    sp.add_argument('file')
    sp = sub.add_parser('import', help='Import settings JSON from file (legacy alias)')
    sp.add_argument('file')

    # --- Audio & Media ---
    aud = sub.add_parser('audio', help='Control PipeWire volume, mute, devices, and per-app streams')
    asub = aud.add_subparsers(dest='action', required=True)
    asub.add_parser('status', help='List audio devices and active playback streams')
    sp = asub.add_parser('volume', help='Set sink volume (0-100 or 0.0-1.0)')
    sp.add_argument('level', type=float)
    asub.add_parser('mute', help='Toggle sink mute')
    sp = asub.add_parser('mic-volume', help='Set microphone volume (0-100 or 0.0-1.0)')
    sp.add_argument('level', type=float)
    asub.add_parser('mic-mute', help='Toggle microphone mute')
    sp = asub.add_parser('default', help='Select default audio sink/source by node ID')
    sp.add_argument('id')
    sp = asub.add_parser('stream-volume', help='Set per-app stream volume (0-100 or 0.0-1.0)')
    sp.add_argument('id')
    sp.add_argument('level', type=float)
    sp = asub.add_parser('stream-mute', help='Toggle mute on an audio stream')
    sp.add_argument('id')

    med = sub.add_parser('media', help='Control MPRIS media playback')
    msub = med.add_subparsers(dest='action', required=True)
    msub.add_parser('play-pause')
    msub.add_parser('next')
    msub.add_parser('previous')
    sp = msub.add_parser('seek')
    sp.add_argument('seconds', type=float)

    # --- Devices, Network, Displays ---
    sub.add_parser('devices', help='List audio, Wi-Fi, and Bluetooth devices')
    wf = sub.add_parser('wifi', help='Control Wi-Fi radio and connections')
    wsub = wf.add_subparsers(dest='action', required=True)
    wsub.add_parser('on')
    wsub.add_parser('off')
    sp = wsub.add_parser('connect')
    sp.add_argument('ssid')
    sp.add_argument('--password', default='')

    bt = sub.add_parser('bluetooth', help='Control Bluetooth power, scan, and devices')
    bsub = bt.add_subparsers(dest='action', required=True)
    bsub.add_parser('on')
    bsub.add_parser('off')
    bsub.add_parser('scan')
    for act in ('connect', 'disconnect', 'pair', 'trust'):
        sp = bsub.add_parser(act)
        sp.add_argument('address', help='MAC address (AA:BB:CC:DD:EE:FF)')

    sp = sub.add_parser('brightness', help='Set display backlight brightness (1-100)')
    sp.add_argument('percent', type=int)
    sp = sub.add_parser('dpms', help='Turn monitor power on or off')
    sp.add_argument('state', choices=['on', 'off'])

    disp = sub.add_parser('displays', help='Inspect or manage multi-monitor layout and main monitor')
    dsub = disp.add_subparsers(dest='action', required=True)
    dsub.add_parser('list')
    dsub.add_parser('status')
    dsub.add_parser('keep')
    dsub.add_parser('revert')
    sp = dsub.add_parser('main', help='Get or set the main monitor (pass output name or "auto")')
    sp.add_argument('monitor', nargs='?', default=None)

    # --- Wallpapers & Theme ---
    wp = sub.add_parser('wallpaper', help='List, apply, or remove wallpapers')
    wpsub = wp.add_subparsers(dest='action', required=True)
    wpsub.add_parser('list', help='Scan wallpaper library')
    sp = wpsub.add_parser('set', help='Apply image or video wallpaper')
    sp.add_argument('path')
    sp.add_argument('--monitor', default='*', help='Monitor name or "*" for all')
    sp = wpsub.add_parser('remove', help='Remove wallpaper assignment')
    sp.add_argument('monitor', nargs='?', default='*')

    sp = sub.add_parser('theme', help='Get or switch shell theme (slime / legacy)')
    sp.add_argument('mode', nargs='?', choices=['slime', 'legacy'])
    sub.add_parser('palette', help='Show active wallpaper-derived color palette')
    ap = sub.add_parser('appearance', help='List available icon/cursor/font appearance assets')
    ap.add_argument('action', nargs='?', default='list', choices=['list'])

    # --- Capture, Recording, Replay, Gaming ---
    sub.add_parser('screenshot', help='Trigger area screenshot capture')
    sp = sub.add_parser('annotate', help='Open screenshot annotation editor on an image')
    sp.add_argument('path')

    rec = sub.add_parser('record', help='Control screen recording')
    rsub = rec.add_subparsers(dest='action', required=True)
    sp = rsub.add_parser('start')
    sp.add_argument('monitor')
    sp.add_argument('--no-audio', action='store_true')
    rsub.add_parser('stop')
    rsub.add_parser('status')

    rep = sub.add_parser('replay', help='Control Instant Replay clip buffer')
    rpsub = rep.add_subparsers(dest='action', required=True)
    sp = rpsub.add_parser('start')
    sp.add_argument('monitor')
    rpsub.add_parser('stop')
    rpsub.add_parser('save')
    rpsub.add_parser('status')
    # Legacy replay aliases
    sub.add_parser('replay-save', help='Save Instant Replay clip (legacy alias)')
    sub.add_parser('replay-stop', help='Stop Instant Replay (legacy alias)')
    sub.add_parser('replay-status', help='Get Instant Replay status (legacy alias)')

    sp = sub.add_parser('game-mode', help='Toggle or set Game Mode')
    sp.add_argument('mode', nargs='?', default='toggle', choices=['toggle', 'on', 'off'])

    # --- Telemetry, Tasks, Weather, Calendar ---
    sub.add_parser('usage', help='Sample live CPU, RAM, swap, and GPU telemetry')
    tsk = sub.add_parser('tasks', help='List or terminate running processes')
    tsub = tsk.add_subparsers(dest='action', required=True)
    tsub.add_parser('list')
    sp = tsub.add_parser('end')
    sp.add_argument('pid', type=int)
    sp.add_argument('start', type=int, help='Process start ticks (from tasks list --json)')
    sp.add_argument('--yes', action='store_true', help='Confirm process termination')

    sub.add_parser('weather', help='Fetch current weather forecast')
    cal = sub.add_parser('calendar', help='List or edit calendar events')
    calsub = cal.add_subparsers(dest='action', required=True)
    calsub.add_parser('list')
    sp = calsub.add_parser('set')
    sp.add_argument('date', help='YYYY-MM-DD')
    sp.add_argument('label')
    sp = calsub.add_parser('clear')
    sp.add_argument('date', help='YYYY-MM-DD')

    # --- Session, Lock, Greeter, Specials ---
    sub.add_parser('lock', help='Lock the screen using the Slime Mascot lock screen')
    sp = sub.add_parser('locked', help='Notify backend of lock state (internal/debug)')
    sp.add_argument('state', choices=['true', 'false'])
    sp = sub.add_parser('power', help='Trigger power/session action (requires --yes)')
    sp.add_argument('action', choices=list(POWER_ACTIONS))
    sp.add_argument('--yes', action='store_true', help='Confirm power action')

    gr = sub.add_parser('greeter', help='Inspect or switch the system greetd login greeter')
    gsub = gr.add_subparsers(dest='action', required=True)
    gsub.add_parser('status')
    sp = gsub.add_parser('enable')
    sp.add_argument('--yes', action='store_true', help='Confirm forcing Gooba Greeter as default')
    gsub.add_parser('disable')

    spc = sub.add_parser('specials', help='List or control Hyprland special workspaces')
    ssub = spc.add_subparsers(dest='action', required=True)
    ssub.add_parser('list')
    sp = ssub.add_parser('toggle')
    sp.add_argument('name')
    sp = ssub.add_parser('move')
    sp.add_argument('name')
    sp = ssub.add_parser('restore')
    sp.add_argument('name')
    sp.add_argument('address')

    # --- Notifications, Apps, Dock, Social, Shortcuts, Notes ---
    sp = sub.add_parser('notify', help='Send a test notification directly to Gooba Shell UI')
    sp.add_argument('summary')
    sp.add_argument('body', nargs='?', default='')
    sp.add_argument('--app', default='gooba-ctl')
    sp.add_argument('--icon', default='dialog-information')
    sp.add_argument('--silent', action='store_true')
    sp.add_argument('--sound-file', default='')

    sp = sub.add_parser('chime', help='Play the shell notification chime sound')
    sp.add_argument('file', nargs='?', default='', help='Optional custom sound file path')

    app = sub.add_parser('apps', help='List installed desktop apps or launch a default role')
    appsub = app.add_subparsers(dest='action', required=True)
    appsub.add_parser('list')
    sp = appsub.add_parser('launch')
    sp.add_argument('role', choices=list(ROLES))

    dk = sub.add_parser('dock', help='Toggle the bottom dock or pin/unpin applications')
    dksub = dk.add_subparsers(dest='action', required=True)
    dksub.add_parser('on', help='Show the bottom app dock')
    dksub.add_parser('off', help='Hide the bottom app dock')
    dksub.add_parser('toggle', help='Toggle the bottom app dock')
    dksub.add_parser('status', help='Inspect current dock configuration')
    sp = dksub.add_parser('pin')
    sp.add_argument('app_id')

    sp = sub.add_parser('social', help='Focus or open a social service tile')
    sp.add_argument('service')

    sh = sub.add_parser('shortcuts', help='List or change managed Hyprland shortcuts')
    shsub = sh.add_subparsers(dest='action', required=True)
    shsub.add_parser('list')
    sp = shsub.add_parser('set')
    sp.add_argument('id')
    sp.add_argument('combo')

    nt = sub.add_parser('notes', help='Inspect notepad session or open a note')
    ntsub = nt.add_subparsers(dest='action', required=True)
    ntsub.add_parser('list')
    sp = ntsub.add_parser('open')
    sp.add_argument('path')

    # --- Security & Updates ---
    sec = sub.add_parser('security', help='Inspect or control local security scans')
    secsub = sec.add_subparsers(dest='action', required=True)
    secsub.add_parser('status')
    sp = secsub.add_parser('start')
    sp.add_argument('kind')
    sp.add_argument('--path', default='')
    secsub.add_parser('cancel')

    upd = sub.add_parser('updates', help='Check or install Gooba Shell GitHub releases')
    usub = upd.add_subparsers(dest='action', required=True)
    usub.add_parser('status')
    usub.add_parser('check')
    sp = usub.add_parser('install')
    sp.add_argument('tag')

    return p


def build_message(args):
    """Map parsed CLI arguments into (request_dict, render_kind)."""
    cmd = args.cmd

    if cmd == 'ping':
        return {'op': 'ping'}, 'ping'
    if cmd == 'doctor':
        return {'op': 'doctor', 'reply': True}, 'doctor'
    if cmd == 'status':
        return {'op': 'debug-snapshot'}, 'status'
    if cmd == 'state':
        return {'op': 'debug-snapshot', 'section': args.section}, 'state'
    if cmd == 'recent':
        filt = [x.strip() for x in args.filter.split(',') if x.strip()]
        return {'op': 'debug-events', 'limit': args.limit, 'filter': filt}, 'recent'
    if cmd == 'ops':
        return {'op': 'debug-ops'}, 'ops'
    if cmd in ('raw', 'json'):
        msg = json.loads(args.payload)
        if not isinstance(msg, dict):
            raise ValueError('JSON payload must be an object')
        msg.setdefault('reply', True)
        if args.wait_ms:
            msg['waitMs'] = args.wait_ms
        if args.expect_key:
            msg['expectKey'] = args.expect_key
        return msg, 'raw'

    if cmd == 'toggle':
        return {'op': 'toggle', 'monitor': args.monitor, 'reply': True}, 'ok'
    if cmd in ('open', 'panel'):
        return {'op': 'panel', 'value': args.name, 'monitor': args.monitor, 'reply': True}, 'ok'
    if cmd == 'close':
        return {'op': 'ui-close', 'reply': True}, 'ok'
    if cmd == 'search':
        return {'op': 'search', 'value': args.query, 'reply': True}, 'search'
    if cmd == 'activate':
        return {'op': 'activate', 'kind': args.kind, 'value': args.id, 'reply': True}, 'ok'
    if cmd == 'workspace':
        return {'op': 'workspace', 'value': args.number, 'monitor': args.monitor, 'reply': True}, 'ok'
    if cmd == 'restart':
        return {'op': 'shell-restart', 'reply': True}, 'ok'

    if cmd == 'config':
        if args.action == 'get':
            return {'op': 'config-get', 'key': args.key}, 'config'
        if args.action == 'set':
            return {'op': 'set', 'key': args.key, 'value': parse_scalar(args.value), 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'
        if args.action == 'list':
            return {'op': 'config-catalog', 'section': args.section}, 'config-catalog'
        if args.action == 'export':
            return {'op': 'export', 'value': args.file, 'reply': True}, 'ok'
        if args.action == 'import':
            return {'op': 'import', 'value': args.file, 'reply': True}, 'ok'
        if args.action == 'reset':
            return {'op': 'reset', 'reply': True}, 'ok'
    if cmd == 'placement':
        return {'op': f'placement-{args.action}', 'reply': True}, 'ok'
    if cmd == 'placement-revert':
        return {'op': 'placement-revert', 'reply': True}, 'ok'
    if cmd == 'export':
        return {'op': 'export', 'value': args.file, 'reply': True}, 'ok'
    if cmd == 'import':
        return {'op': 'import', 'value': args.file, 'reply': True}, 'ok'

    if cmd == 'audio':
        if args.action == 'status':
            return {'op': 'audio-refresh', 'reply': True}, 'audio'
        if args.action == 'volume':
            lvl = args.level / 100.0 if args.level > 1.0 else args.level
            return {'op': 'volume', 'value': lvl, 'reply': True}, 'ok'
        if args.action == 'mute':
            return {'op': 'mute', 'reply': True}, 'ok'
        if args.action == 'mic-volume':
            lvl = args.level / 100.0 if args.level > 1.0 else args.level
            return {'op': 'mic-volume', 'value': lvl, 'reply': True}, 'ok'
        if args.action == 'mic-mute':
            return {'op': 'mic', 'reply': True}, 'ok'
        if args.action == 'default':
            return {'op': 'audio-default', 'value': args.id, 'reply': True}, 'audio'
        if args.action == 'stream-volume':
            lvl = args.level / 100.0 if args.level > 1.0 else args.level
            return {'op': 'stream-volume', 'id': args.id, 'value': lvl, 'reply': True}, 'audio'
        if args.action == 'stream-mute':
            return {'op': 'stream-mute', 'id': args.id, 'reply': True}, 'audio'

    if cmd == 'media':
        if args.action == 'seek':
            return {'op': 'seek', 'value': args.seconds, 'reply': True}, 'ok'
        return {'op': 'media', 'value': args.action, 'reply': True}, 'ok'

    if cmd == 'devices':
        return {'op': 'devices', 'reply': True}, 'devices'
    if cmd == 'wifi':
        if args.action in ('on', 'off'):
            return {'op': 'wifi', 'value': args.action == 'on', 'reply': True}, 'ok'
        return {'op': 'wifi-connect', 'value': args.ssid, 'password': args.password, 'reply': True}, 'ok'
    if cmd == 'bluetooth':
        if args.action in ('on', 'off'):
            return {'op': 'bluetooth', 'value': args.action == 'on', 'reply': True}, 'ok'
        if args.action == 'scan':
            return {'op': 'bt-scan', 'reply': True}, 'ok'
        return {'op': 'bt-connect', 'value': args.address, 'action': args.action, 'reply': True}, 'ok'
    if cmd == 'brightness':
        return {'op': 'brightness', 'value': args.percent, 'reply': True}, 'ok'
    if cmd == 'dpms':
        return {'op': 'dpms', 'value': args.state, 'reply': True}, 'ok'
    if cmd == 'displays':
        if args.action == 'main':
            if args.monitor is None:
                return {'op': 'config-get', 'key': 'displays.main'}, 'config'
            val = '' if args.monitor.lower() in ('auto', 'none', 'first') else args.monitor
            return {'op': 'set', 'key': 'displays.main', 'value': val, 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'
        return {'op': f'displays-{args.action}', 'reply': True}, 'displays'

    if cmd == 'wallpaper':
        if args.action == 'list':
            return {'op': 'wallpaper-library', 'reply': True, 'waitMs': 4000, 'expectKey': 'wallpaperLibrary'}, 'wallpaper'
        if args.action == 'set':
            return {'op': 'wallpaper', 'value': args.path, 'monitor': args.monitor, 'reply': True}, 'wallpaper'
        return {'op': 'wallpaper-remove', 'value': args.monitor, 'reply': True}, 'ok'
    if cmd == 'theme':
        if not args.mode:
            return {'op': 'config-get', 'key': 'appearance.theme'}, 'config'
        return {'op': 'set', 'key': 'appearance.theme', 'value': args.mode, 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'
    if cmd == 'palette':
        return {'op': 'debug-snapshot', 'section': 'palette'}, 'palette'
    if cmd == 'appearance':
        return {'op': 'appearance-list', 'reply': True}, 'appearance'

    if cmd == 'screenshot':
        return {'op': 'screenshot', 'reply': True}, 'ok'
    if cmd == 'annotate':
        return {'op': 'annotate', 'value': args.path, 'reply': True}, 'ok'
    if cmd == 'record':
        if args.action == 'start':
            return {'op': 'record-start', 'monitor': args.monitor, 'audio': not args.no_audio, 'reply': True}, 'ok'
        return {'op': f'record-{args.action}', 'reply': True}, 'record'
    if cmd == 'replay':
        if args.action == 'start':
            return {'op': 'replay-start', 'monitor': args.monitor, 'reply': True}, 'replay'
        return {'op': f'replay-{args.action}', 'reply': True}, 'replay'
    if cmd in ('replay-save', 'replay-stop', 'replay-status'):
        return {'op': cmd, 'reply': True}, 'replay'
    if cmd == 'game-mode':
        if args.mode == 'toggle':
            return {'op': 'game-mode', 'reply': True}, 'ok'
        return {'op': 'set', 'key': 'gaming.enabled', 'value': args.mode == 'on', 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'

    if cmd == 'usage':
        return {'op': 'usage', 'reply': True}, 'usage'
    if cmd == 'tasks':
        if args.action == 'list':
            return {'op': 'tasks', 'reply': True}, 'tasks'
        return {'op': 'task-end', 'pid': args.pid, 'start': args.start, 'confirmed': bool(args.yes), 'reply': True}, 'tasks'
    if cmd == 'weather':
        return {'op': 'weather', 'reply': True, 'waitMs': 6000, 'expectKey': 'weather'}, 'weather'
    if cmd == 'calendar':
        if args.action == 'list':
            return {'op': 'calendar-events', 'reply': True}, 'calendar'
        if args.action == 'set':
            return {'op': 'calendar-event-set', 'date': args.date, 'label': args.label, 'reply': True}, 'calendar'
        return {'op': 'calendar-event-set', 'date': args.date, 'label': '', 'reply': True}, 'calendar'

    if cmd == 'lock':
        return {'op': 'lock', 'reply': True}, 'ok'
    if cmd == 'locked':
        return {'op': 'locked', 'value': args.state == 'true', 'reply': True}, 'ok'
    if cmd == 'power':
        return {'op': 'power', 'value': args.action, 'confirmed': bool(args.yes), 'reply': True}, 'ok'
    if cmd == 'greeter':
        if args.action == 'status':
            return {'op': 'greeter-status', 'reply': True}, 'greeter'
        if args.action == 'enable':
            return {'op': 'greeter-set', 'enabled': True, 'confirmed': bool(args.yes), 'reply': True, 'waitMs': 1500}, 'greeter'
        return {'op': 'greeter-set', 'enabled': False, 'confirmed': True, 'reply': True, 'waitMs': 1500}, 'greeter'
    if cmd == 'specials':
        if args.action == 'list':
            return {'op': 'special-list', 'reply': True}, 'specials'
        if args.action == 'restore':
            return {'op': 'special-restore', 'value': args.name, 'address': args.address, 'reply': True}, 'specials'
        return {'op': f'special-{args.action}', 'value': args.name, 'reply': True}, 'specials'

    if cmd == 'notify':
        return {
            'op': 'notify-send',
            'summary': args.summary,
            'body': args.body,
            'app': args.app,
            'icon': args.icon,
            'silent': bool(args.silent),
            'soundFile': args.sound_file,
            'reply': True,
        }, 'ok'
    if cmd == 'chime':
        return {'op': 'notification-sound', 'file': args.file, 'reply': True}, 'ok'
    if cmd == 'apps':
        if args.action == 'list':
            return {'op': 'applications', 'reply': True}, 'apps'
        return {'op': 'launch-role', 'value': args.role, 'reply': True}, 'ok'
    if cmd == 'dock':
        if args.action == 'status':
            return {'op': 'config-get', 'key': 'dock'}, 'config'
        if args.action in ('on', 'off'):
            return {'op': 'set', 'key': 'dock.enabled', 'value': args.action == 'on', 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'
        if args.action == 'toggle':
            cur = send_request(args.socket, {'op': 'config-get', 'key': 'dock.enabled'}, timeout=args.timeout)
            cur_val = bool((cur.get('data') or {}).get('value', False))
            return {'op': 'set', 'key': 'dock.enabled', 'value': not cur_val, 'id': f'cli-{int(time.time()*1000)}', 'reply': True}, 'config'
        return {'op': 'dock-pin', 'value': args.app_id, 'reply': True}, 'ok'
    if cmd == 'social':
        return {'op': 'social-open', 'value': args.service, 'reply': True}, 'ok'
    if cmd == 'shortcuts':
        if args.action == 'list':
            return {'op': 'shortcuts-list', 'reply': True}, 'shortcuts'
        return {'op': 'shortcut-set', 'id': args.id, 'value': args.combo, 'reply': True}, 'shortcuts'
    if cmd == 'notes':
        if args.action == 'list':
            return {'op': 'notes-session', 'reply': True}, 'notes'
        return {'op': 'note-open', 'value': args.path, 'reply': True}, 'notes'

    if cmd == 'security':
        if args.action == 'start':
            return {'op': 'security-start', 'value': args.kind, 'path': args.path, 'reply': True}, 'security'
        return {'op': f'security-{args.action}', 'reply': True}, 'security'
    if cmd == 'updates':
        if args.action == 'install':
            return {'op': 'update-install', 'value': args.tag, 'reply': True}, 'updates'
        if args.action == 'check':
            return {'op': 'update-check', 'reply': True, 'waitMs': 5000, 'expectKey': 'updates'}, 'updates'
        return {'op': 'update-status', 'reply': True}, 'updates'

    raise ValueError(f'Unhandled command: {cmd}')


def _hoist_global_flags(argv):
    """Allow global flags (--json, --trace, --timeout, --socket, --no-color) anywhere in argv."""
    bool_flags = {'-j', '--json', '-t', '--trace', '--no-color'}
    val_flags = {'--timeout', '--socket'}
    front, rest = [], []
    i = 0
    while i < len(argv):
        tok = argv[i]
        if tok == '--':
            rest.extend(argv[i:])
            break
        if tok in bool_flags:
            front.append(tok)
            i += 1
        elif tok in val_flags and i + 1 < len(argv):
            front.extend([tok, argv[i + 1]])
            i += 2
        elif any(tok.startswith(f + '=') for f in val_flags):
            front.append(tok)
            i += 1
        else:
            rest.append(tok)
            i += 1
    return front + rest


def main(argv=None, prog_name=None):
    prog = prog_name or Path(sys.argv[0]).name or 'gooba-ctl'
    raw_argv = list(sys.argv[1:] if argv is None else argv)
    parser = build_parser(prog)
    args = parser.parse_args(_hoist_global_flags(raw_argv))
    use_color = sys.stdout.isatty() and not args.no_color and not os.environ.get('NO_COLOR')
    c = Palette(use_color)

    try:
        if args.cmd == 'events':
            filt = [x.strip() for x in args.filter.split(',') if x.strip()]
            return stream_events(args.socket, filt, args.include_audio_levels, args.raw or args.json, c)
        if args.cmd == 'logs':
            return read_logs(args.target, args.lines, args.follow)

        msg, kind = build_message(args)
        if args.trace:
            print(c.dim('→ request: ') + json.dumps(msg, ensure_ascii=False), file=sys.stderr)
        resp = send_request(args.socket, msg, timeout=args.timeout)
        if args.trace:
            ms = resp.get('durationMs')
            evs = resp.get('events') or []
            print(c.dim(f'← ok={resp.get("ok")} duration={ms}ms events={len(evs)}'), file=sys.stderr)
            for idx, ev in enumerate(evs):
                print(c.dim(f'  [{idx}] ') + json.dumps(ev, ensure_ascii=False), file=sys.stderr)

        if not resp.get('ok'):
            raise RuntimeError(resp.get('error') or 'Command failed')

        data = resp.get('data')
        if args.json:
            print_json(resp if args.trace else (data if data is not None else resp))
        else:
            render_pretty(kind, resp, data, c)
        return 0
    except (OSError, RuntimeError, ValueError, json.JSONDecodeError) as e:
        print(c.red('error: ') + str(e), file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
