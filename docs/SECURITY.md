# Gooba Security — manual core

Open **Settings → System → Security**. No scheduled scans, real-time watchers, startup scans, signature update jobs, quarantine or automatic remediation are enabled or installed. Opening the page only reads the latest local report. This feature does not change independent security services already on the machine.

Three explicit actions:

- **Local security check**: selected kernel protections, readable CPU vulnerability/mitigation states, home/SSH/shell-startup permissions, and an inventory of listening TCP/UDP sockets. Does not read private-key contents. Listening sockets alone are not labeled threats. No network requests or elevation.
- **Scan files**: type a file or directory path. Uses an installed `clamscan` with existing signatures. No uploads, deletion, moves or quarantine. Limits: 64 MiB/file, 256 MiB/container, 12 archive levels, 24 directory levels, 10 seconds per file, 14 minutes for the scan command. No following symlinks or crossing filesystems. Encryption and resource-limit findings are marked incomplete rather than malware. Known signature detections require review, not automatic action.
- **Package advisories (online)**: explicitly runs installed `arch-audit`, contacting its configured Arch security tracker. Reports advisory matches and does not update software. The data source's freshness/completeness is not independently verified. AUR, Flatpak, Python packages, containers and manually installed software are not covered.

Verdicts are **pass** (one specific check only), **review**, **detection**, **incomplete**, **unknown**, and **info**. No global safety score or “system clean” verdict. A kernel mitigation/configuration check is not an exploitability assessment. Firewall effectiveness, disk encryption, Secure Boot, rootkits, behavioral detection and comprehensive persistence inspection are not implemented.

## Process and data lifecycle

Only one scan at a time. Scan workers run outside the shell event loop at nice +10 and idle I/O priority when `ionice` is available. Cancel kills the owned process group; shutdown cancels it too. Supervised workers terminate their process group if their parent service dies. Scanner output is bounded at 512 KiB, reports at 200 findings, and the supervisor has a 15-minute watchdog. Peak scanner memory is not hard-capped, so file scans are deliberately manual.

The latest completed report is stored locally in `~/.config/gooba-shell/security/latest.json` with mode 0600, in a newly created 0700 directory. Reports can contain local filenames and listening addresses; they are never sent to an external service. The in-panel online package check retrieves advisory information; it does not upload files. No secrets or file contents are stored in the report. Cancellation reports incomplete status and does not overwrite the last completed report.

Optional dependencies: `clamav` and `arch-audit`. Both were already installed during development. Gooba does not install them, start their daemons or refresh definitions automatically. Use the existing administrator-managed update workflow when definitions are old.

## Measured performance

Manual benchmark on this machine, 2026-11-16:

| Workload | Wall time including worker startup | Peak individual process RSS |
|---|---:|---:|
| Local checks, five runs | median 0.0323 s; range 0.0319–0.0339 s | up to 18.3 MiB |
| ClamAV, two tiny files including harmless EICAR test | 3.626 s | 973.0 MiB |

The file scan consumed 3.59 CPU seconds and correctly detected the EICAR test signature. The temporary corpus was deleted after measurement. It contained no real malware. This benchmark measures startup/definition-loading overhead and a tiny corpus, not large-directory throughput or detection efficacy against unknown threats. Memory is the maximum individual worker/child RSS, not simultaneous aggregate memory.

The installed daily database was about 140 days old, dated June 29; that materially limits current-threat detection. No definition updates were run. Online advisory checks were parser-tested with fixtures but not exercised against the live tracker. Idle behavior was tested structurally and through the GUI: initialization/status reads do not spawn a scan. No separate resident scanner is introduced; the Settings page still uses the existing shell process.

Reproduce explicitly:

```sh
python3 ~/.config/gooba-shell/app/tools/benchmark_security.py
```

Raw results: [security-benchmark.json](security-benchmark.json). Tests cover unknown/failed checks, immutable inputs, permission findings, scan-limit versus malware classification, bounded output/timeouts, safe argument handling, private reports, idle GUI behavior, duplicate-run rejection and cancellation of a running worker.

Implementation: `backend/security_scan.py`, `backend/security_manager.py`, and `ui/SecurityPanel.qml`.

References: [ClamAV scanning documentation](https://docs.clamav.net/manual/Usage/Scanning.html), [ClamAV scanner options](https://github.com/Cisco-Talos/clamav/blob/main/docs/man/clamscan.1.in), and [Arch's arch-audit manual](https://man.archlinux.org/man/arch-audit.1.en).
