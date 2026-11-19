#!/usr/bin/env bash
set -euo pipefail
command -v pacman >/dev/null || { echo 'Run this script on Arch Linux.' >&2; exit 1; }
# Explicit installer: do not use sudo when starting the shell itself.
quickshell_package=()
# Keep an existing provider, such as quickshell-git, instead of replacing it.
command -v quickshell >/dev/null || quickshell_package=(quickshell)
sudo pacman -Syu --needed "${quickshell_package[@]}" qt6-declarative qt6-svg qt6-multimedia qt6-multimedia-ffmpeg python python-gobject python-pillow ffmpeg \
  cava wireplumber pipewire-audio libpulse playerctl networkmanager bluez bluez-utils brightnessctl swayidle hyprlock \
  wl-clipboard grim slurp libnotify zenity xdg-user-dirs glib2 gvfs inter-font ttf-dejavu noto-fonts
printf '\nDependencies installed. NetworkManager and Bluetooth must be enabled if you use those controls.\n'

# Optional Game bar recording: install gpu-screen-recorder if it is not already available.
