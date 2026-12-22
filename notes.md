# Research notes

- Upstream build guide: https://github.com/koreader/koreader/blob/master/doc/Building.md
- macOS is supported for the desktop emulator. Upstream recommends GNU make and other GNU tools; SDL supplies the desktop window.
- Upstream stable release discovered on 2026-12-22: v2026.07.1.
- Desktop simulation can use a 600x800 window but cannot reproduce Kindle power management, framebuffer races, Wi-Fi firmware, CPU/memory constraints, or startup services.
- Upstream v2026.07.2 resolves to the same source commit as v2026.07.1; the generated emulator banner selects v2026.07.2.
- Completed results and limitations live in `docs/local-lab.md` and `docs/audio.md`; no device changes were made.
- Read-only USB inspection found no existing KOReader/extension/recognised KUAL application files. Runtime launchability remains unestablished; USB evidence cannot prove root-filesystem state.
- Original backup preserved: 365 files; current device differs only in four host-volume metadata files. No file additions/deletions or reading-content differences were found. Repeated device and backup snapshots were stable.
- `device_inspection.py` and `privacy_audit.py` emit aggregate-only reports under ignored `artifacts/`. `verify-local.sh` runs the independent Mac checks without accessing the device.
