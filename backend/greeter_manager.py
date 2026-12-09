"""Inspect and manage the system greetd login greeter configuration."""
import re
import shutil
import subprocess
from pathlib import Path

GREETD_CONFIG = Path('/etc/greetd/config.toml')
GOOBA_GREETER_CMD = '/usr/local/share/gooba-greeter/bin/gooba-greeter'
BACKUP_CONFIG = Path('/var/cache/gooba-greeter/previous-greetd.toml')
FALLBACK_BACKUP = Path('/etc/greetd/config.toml.bak')
OTHER_DMS = ('sddm', 'gdm', 'lightdm', 'ly', 'lxdm')


def _parse_greetd_command(path):
    try:
        text = Path(path).read_text(errors='replace')
    except OSError:
        return ''
    in_default = False
    for raw in text.splitlines():
        line = raw.split('#', 1)[0].strip()
        if not line:
            continue
        if line.startswith('[') and line.endswith(']'):
            in_default = (line == '[default_session]')
            continue
        if in_default:
            m = re.match(r'^command\s*=\s*"([^"]+)"', line)
            if m:
                return m.group(1).strip()
            m2 = re.match(r"^command\s*=\s*'([^']+)'", line)
            if m2:
                return m2.group(1).strip()
    return ''


def identify_greeter(command):
    low = (command or '').lower()
    if not low:
        return ''
    if 'gooba-greeter' in low:
        return 'Gooba Greeter'
    if 'dms-greeter' in low or 'dankmaterialshell' in low:
        return 'DankMaterialShell (dms-greeter)'
    if 'tuigreet' in low:
        return 'tuigreet'
    if 'regreet' in low:
        return 'ReGreet'
    if 'gtkgreet' in low:
        return 'gtkgreet'
    if 'agreety' in low:
        return 'agreety'
    if 'qmlgreet' in low:
        return 'qmlgreet'
    first = command.split()[0]
    return Path(first).name or command


def _service_enabled(name):
    if not shutil.which('systemctl'):
        return False
    try:
        r = subprocess.run(['systemctl', 'is-enabled', name], capture_output=True, text=True, timeout=2)
        return r.returncode == 0 and r.stdout.strip() == 'enabled'
    except (OSError, subprocess.SubprocessError):
        return False


def _greetd_restart_required(config_path):
    """True if the currently running greetd daemon started before config.toml was modified."""
    if not shutil.which('systemctl') or not Path(config_path).is_file():
        return False
    try:
        mtime = Path(config_path).stat().st_mtime
        r = subprocess.run(
            ['systemctl', 'show', '-p', 'ActiveEnterTimestamp', '-p', 'SubState', 'greetd.service'],
            capture_output=True, text=True, timeout=2
        )
        if r.returncode != 0:
            return False
        props = {}
        for line in r.stdout.splitlines():
            k, _, v = line.partition('=')
            props[k.strip()] = v.strip()
        if props.get('SubState') != 'running':
            return False
        ts = props.get('ActiveEnterTimestamp', '')
        if not ts:
            return False
        d = subprocess.run(['date', '-d', ts, '+%s'], capture_output=True, text=True, timeout=2)
        if d.returncode == 0 and d.stdout.strip().isdigit():
            started_at = int(d.stdout.strip())
            return mtime > started_at + 1
    except (OSError, subprocess.SubprocessError, ValueError):
        pass
    return False


def _installed_greeter_outdated():
    """True when the installed /usr/local/share/gooba-greeter copy differs from the app tree."""
    root = Path(__file__).resolve().parents[1]
    pairs = (
        (root / 'bin/gooba-greeter', Path('/usr/local/share/gooba-greeter/bin/gooba-greeter')),
        (root / 'greeter/shell.qml', Path('/usr/local/share/gooba-greeter/greeter/shell.qml')),
        (root / 'ui/SlimeMascotAuth.qml', Path('/usr/local/share/gooba-greeter/greeter/SlimeMascotAuth.qml')),
    )
    for src, dst in pairs:
        try:
            if src.is_file() and dst.is_file() and src.read_bytes() != dst.read_bytes():
                return True
        except OSError:
            continue
    return False


def greeter_status(config_path=GREETD_CONFIG, backup_path=BACKUP_CONFIG):
    cmd = _parse_greetd_command(config_path)
    greetd_installed = bool(shutil.which('greetd'))
    greetd_enabled = _service_enabled('greetd')
    other_dms = [dm for dm in OTHER_DMS if _service_enabled(dm)]

    is_gooba = ('gooba-greeter' in cmd) and greetd_enabled and not other_dms
    if other_dms and not greetd_enabled:
        active_name = ', '.join(dm.upper() for dm in other_dms)
    elif cmd:
        active_name = identify_greeter(cmd)
    elif greetd_installed:
        active_name = 'greetd (unconfigured)'
    else:
        active_name = 'None detected'

    backup_file = backup_path if Path(backup_path).is_file() else (FALLBACK_BACKUP if FALLBACK_BACKUP.is_file() else None)
    backup_cmd = _parse_greetd_command(backup_file) if backup_file else ''
    backup_name = identify_greeter(backup_cmd) if backup_cmd else ''

    return {
        'enabled': is_gooba,
        'activeGreeter': active_name,
        'activeCommand': cmd,
        'greetdInstalled': greetd_installed,
        'greetdEnabled': greetd_enabled,
        'otherDms': other_dms,
        'hasBackup': bool(backup_file and backup_cmd and 'gooba-greeter' not in backup_cmd),
        'backupGreeter': backup_name if 'gooba-greeter' not in backup_cmd else '',
        'pkexecAvailable': bool(shutil.which('pkexec')),
        'restartRequired': is_gooba and _greetd_restart_required(config_path),
        'updateAvailable': is_gooba and _installed_greeter_outdated(),
        'busy': False,
        'error': '',
    }
