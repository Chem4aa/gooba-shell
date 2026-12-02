# Shell updates

Private-repository limitation: the updater currently sends unauthenticated
requests. It cannot check or download releases from this private repository,
even when GitHub CLI is logged in. Use authenticated GitHub CLI or the website
to download releases; do not change repository visibility to enable updates.

Settings → System → Advanced contains **Check for updates**, release notes and **Install update**. Automatic checks are enabled by default and can be disabled there. Checks begin after one minute of shell uptime and run at most once per day, including failed attempts. They contact GitHub's latest stable release API for `Chem4aa/gooba-shell`; no user files are sent. Manual checks are available at any time. A new release produces a notification. Downloads and installation require clicking Install update.

The updater accepts stable `vMAJOR.MINOR.PATCH` (or unprefixed) tags, skips drafts/prereleases and refuses downgrades. A release without compatible assets is displayed but cannot be installed. Network, checksum and archive errors leave the current installation in place. The checksum detects corruption; trust ultimately comes from the repository's HTTPS release assets, not an independent signing key.

Installation replaces only `~/.config/gooba-shell/app` with a validated archive using an atomic directory exchange. Settings, notes, wallpapers, user data and the installer manifest stay in place. The previous app and copies of configuration are kept under `~/.config/gooba-shell/backups/updates/`. Restart Gooba Shell from Advanced after installation. Updates cannot install new system dependencies or migrate external compositor configuration; releases using this updater must remain compatible with the installed integration. Document any additional requirements in release notes.

## Publishing compatible releases

From a reviewed, distributable source tree:

```sh
python tools/build_release.py --version v0.1.0 --output /tmp/gooba-release
```

The tool packages the source, sets its VERSION, validates extraction, and generates:

- `gooba-shell-v0.1.0.tar.gz`
- `gooba-shell-v0.1.0.tar.gz.sha256`

Attach both files to the **published stable GitHub Release with exactly that tag** in `Chem4aa/gooba-shell`. GitHub's automatically generated source archives are not updater assets. The tool does not publish, push, or create a release. Increment the version for subsequent releases. Review the source and test each package before publication; do not package a user's settings or private files.

## Recovery

If an installed release cannot start, stop the shell and move its `app` directory aside, then copy the selected backup's `app` directory back to `~/.config/gooba-shell/app` (preserving symlinks, for example with `cp -a`). Start `~/.local/bin/isle`. Restore configuration copies only if needed; an update itself does not replace preferences. Keep the original `install.json` so uninstall can still restore the pre-install configuration.
