# Device inspection and independent development report

Date: **2026-12-22**. Target: original Kindle Touch D01200, firmware **5.3.7.3**.

## Decision

**The model is an upstream KOReader target, but an already-usable third-party runtime was not established on this connected device.**

Read-only USB inspection found no KOReader directory, KOReader entry scripts, extensions directory, recognised KUAL launcher, or USB-network application directory. There were no launcher-name matches among document filenames. These findings do **not** prove that the hidden root filesystem is stock: USB storage does not expose the complete operating system, and no app was launched on the physical device.

Accordingly, **no on-device application installation or configuration was attempted**. No firmware, certificates, system keys, boot configuration or device settings were changed. Development and configuration continued independently on the Mac.

## Device and backup verification

| Check | Verified result |
|---|---|
| USB-visible firmware | 5.3.7.3 |
| Files readable in current volume | 365 regular files; no read errors |
| Files readable in original backup | 365 regular files; no read errors |
| Total regular-file bytes, each tree | 406,291,587 |
| Device versus original backup | Four changed **host-volume metadata** files; no other changed files, additions or deletions |
| Device before/after inspection | All regular-file content hashes and symlink comparisons matched |
| Backup before/after verification | All regular-file content hashes and symlink comparisons matched |
| Backup updates | None; original preserved as-is |

The four metadata differences are not treated as missing books or backup corruption. They were not copied over or "fixed." Hash comparisons establish the observed content state, not the absence of every possible operating-system access-time/volume-metadata update outside the checks. This remains a USB-file backup, not a full system image.

`scripts/device_inspection.py` provides a repeatable read-only inspection. It does not execute device scripts, follow symlinks into other trees, print personal filenames, or export per-file hashes. Output is restricted to the project's ignored `artifacts/` directory.

## Completed independent work

- Added privacy-preserving device/backup snapshots and tests for absent/present runtime evidence, changed content, symlinks, report destinations and read errors.
- Hardened Git exclusions for backups, local state, packages, credentials and media. Added a candidate-file audit covering common credential/private-key/device-serial patterns and accidentally tracked ignored files.
- Hardened the audio controller: malformed saved state and metadata, rejected commands, launch cleanup, timer cancellation, paused timer expiry, EOF position retention, and unavailable state storage.
- Configured the Mac emulator's ordinary plugin directory with the Touch Audio frontend. **No ARM decoder was placed in the Mac profile.** Device-model gating prevents accidental playback through that backend on the Mac.
- Verified discovery/loading through KOReader's actual plugin loader, menu registration, and LuaSettings persistence.
- Smoke-tested the configured desktop profile with SDL's dummy driver: audio plugin loaded, EPUB rendered, graceful shutdown completed. This was not a visible-window touch test.
- Added `scripts/verify-local.sh` to repeat the independent checks without accessing the connected Kindle.
- Refreshed the local staged prototype; it remains experimental and was not deployed.

## Verified functionality and limits

| Area | Verified locally | Not yet verified on Kindle |
|---|---|---|
| EPUB/PDF | Native rendering, navigation and separate-process progress persistence | Real touch/display latency, memory limits and suspend behavior |
| Catalogues | Local OPDS browsing/search; byte-identical EPUB/PDF downloads; public HTTPS OPDS parsing | Old device Wi-Fi/TLS stack and public book downloads on-device |
| Organisation | New OPDS downloads filed by metadata; duplicate and reading-state protection | Kindle FAT filesystem and device performance |
| Sleep screens | Book cover/custom image rendering at 600×800 | Native firmware interaction and real sleep/wake |
| Audiobook controls | Controller state, commands, timer/failure cases, FIFO transport against a test double, real menu/settings integration | Audible MP3/M4B playback, native chapter compatibility, accurate audible resume, speed quality and output routing |
| Audio codecs | Six native **Mac FFmpeg** MP3/AAC-M4B seek/speed checks | Downloaded ARM MPlayer/FFmpeg execution |
| Resource use | Lightweight architecture and static binary analysis | Actual Touch CPU, RSS, battery draw and thermal behavior |

Current results: **28 Python tests, 9 native KOReader acceptance checks and 6 Mac codec/seek/speed checks passed**. Four rendering/sleep-screen screenshots passed content checks; the preceding visual inspection is documented in [local-lab.md](local-lab.md). Python/Lua syntax and shell checks also pass.

## Outstanding dependencies

1. **Evidence of an already-working supported application runtime/launcher on the physical Touch.** USB inspection did not establish one, so there is currently no verified application deployment path to use.
2. Once such a runtime is established, documented application installation/configuration and physical-device tests remain to be performed. The compatible KOReader package family is **`kindle`**; no firmware update or factory reset is needed for the local work.
3. Audio needs actual speaker/headphone output, MP3/AAC-M4B chapter and seeking tests, power-management tests and CPU/RAM/battery measurements.
4. The historical MPlayer binary is not a maintained general-purpose media parser. Trusted offline files and a reproducible, maintained legacy-compatible decoder build are preferable before routine use. Redistribution also requires the decoder's own licensing/source obligations.
5. Continuous on-device Z-Library discovery, device boot autostart, and audible playback during real sleep remain unverified; local catalogue/screensaver tests do not establish those features.

These dependencies do not block the independent Mac laboratory.

## Privacy and repository handling

- Backup, generated media, local profiles, reports, third-party binaries and staging remain ignored by Git.
- Reports contain aggregate counts and public model/firmware information—not device serials, account identifiers, credentials, book names or book contents.
- The current candidate-file privacy audit passes; no ignored private files are tracked. Pattern checks are a guardrail, not proof that every conceivable secret format is detectable.
- No commit or push was performed as part of this inspection.

## Repeat local verification

```sh
bash scripts/verify-local.sh --public
```

Omit `--public` to omit the public-catalogue integration check. The test harness still uses loopback HTTP for its synthetic catalogue; no everyday self-hosted service is required by the intended device workflow. Raw local evidence is in ignored `artifacts/device-inspection.json`, `artifacts/privacy-audit.json`, `artifacts/python-tests.xml`, the emulator logs and audio JSON reports.

See [audio.md](audio.md) for binary hashes/architecture and audio-specific limits, and [local-lab.md](local-lab.md) for emulator setup. The native plugin-loading procedure follows the pinned upstream [`frontend/pluginloader.lua`](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/pluginloader.lua) implementation.
