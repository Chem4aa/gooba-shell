#!/usr/bin/env bash
# Install from a checkout as the desktop user; never launch the shell as root.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
deps=false
check=false
args=()
while (($#)); do
    case "$1" in
        --dependencies) deps=true; shift ;;
        --check) check=true; shift ;;
        --integrate|--uninstall) args+=("$1"); shift ;;
        --home) [[ $# -ge 2 ]] || { echo '--home needs a path' >&2; exit 2; }; args+=("$1" "$2"); shift 2 ;;
        -h|--help)
            cat <<'EOF'
Usage: ./install.sh [--check] [--dependencies] [--integrate] [--home PATH]
       ./install.sh --uninstall [--home PATH]

Default: install user files, then print the Hyprland integration instructions.
--check         Report missing runtime commands without changing anything.
--dependencies  First update Arch/CachyOS and install packages using sudo.
--integrate     Add managed startup/keybinding blocks to an existing Hyprland config.
--home PATH     Install into another home (useful for testing).
--uninstall     Restore files recorded by the existing installer manifest.

An existing installation is deliberately refused. Do not uninstall a working
desktop just to create a Git repository. See docs/REPOSITORY.md.
EOF
            exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done
if $check; then
    missing=0
    for cmd in python3 quickshell hyprctl ffmpeg wpctl playerctl nmcli bluetoothctl brightnessctl swayidle hyprlock gio wl-copy grim slurp cava; do
        if command -v "$cmd" >/dev/null; then printf 'OK       %s\n' "$cmd";
        else printf 'MISSING  %s\n' "$cmd"; missing=1; fi
    done
    echo 'This checks commands only; hardware, Qt modules and session services need a live desktop check.'
    exit "$missing"
fi
((EUID != 0)) || { echo 'Run as your desktop user, not root.' >&2; exit 1; }
command -v python3 >/dev/null || { echo 'Install Python 3 first.' >&2; exit 1; }
# Validate before an optional system update; reuse the installer's path rules.
python3 - "$root" "${args[@]}" <<'PY'
import argparse, os, sys
from pathlib import Path
p = argparse.ArgumentParser()
p.add_argument('source', type=Path)
p.add_argument('--home', type=Path, default=Path.home())
p.add_argument('--integrate', action='store_true')
p.add_argument('--uninstall', action='store_true')
a = p.parse_args()
home = a.home.expanduser().resolve()
config = Path(os.environ.get('XDG_CONFIG_HOME', home/'.config')) if home == Path.home() else home/'.config'
base = config/'gooba-shell'
if not a.uninstall:
    if (base/'install.json').exists():
        p.error('Already installed; existing desktop was left untouched. See docs/REPOSITORY.md.')
    if a.source == base/'app' or base/'app' in a.source.parents:
        p.error('Run from a separate source checkout.')
    if a.integrate and not any((config/'hypr'/f).exists() for f in ('hyprland.lua', 'hyprland.conf')):
        p.error('Start/configure Hyprland first, or omit --integrate.')
PY
if $deps; then
    for arg in "${args[@]}"; do
        [[ $arg != --uninstall ]] || { echo 'Do not combine --dependencies and --uninstall.' >&2; exit 2; }
    done
    bash "$root/dependencies.sh"
fi
exec python3 "$root/install.py" "${args[@]}"
