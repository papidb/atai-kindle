# Kindle Touch handover

> **Superseded 2026-12-22.** Work resumed at the owner's request; the Kindle is now jailbroken and runs KOReader. See [docs/device-setup.md](docs/device-setup.md). The text below records the state before that.

**2026-12-22 — work stopped at the owner's request.** No further development, research, test runs or device changes are authorised by this handover. This summary uses existing records; no fresh device inspection was performed.

## Physical device: last verified state

- Kindle Touch D01200; USB-visible firmware **5.3.7.3**.
- No firmware updates, resets, application installations or device configuration changes were performed in this project.
- Last USB inspection found no KOReader, extensions directory or recognised KUAL launcher. **A usable third-party runtime was not established.** USB inspection cannot establish the hidden root-filesystem state.
- **No requested reader, catalogue, screensaver or audiobook feature has been verified operational on the physical Kindle.**

## Backup and preservation

- Original USB-file backup remains under **`backups/`**, excluded from Git. It is not a complete system image.
- Last verification: device and backup each contained **365 regular files / 406,291,587 bytes**, with no read errors. Both remained content-identical across their respective before/after checks.
- Four host-volume metadata files differed between device and original backup; no other content differences or added/missing files were found. The backup was not updated.
- Existing source, local configuration, downloaded artifacts and test evidence are retained. Backups, personal content, credentials and downloaded binaries remain excluded from Git.

## Completed work and existing files

| Location | Contents |
|---|---|
| `vendor/koreader/` | Pinned KOReader source and native macOS build; ignored by Git |
| `local/profile/` | Mac emulator configuration: `settings.reader.lua`, `settings/opds.lua`, patches and frontend plugin; ignored |
| `extensions/` | Experimental OPDS download-organisation patch |
| `audio/touch-audio.koplugin/` | Experimental MPlayer controller/frontend; **not installed on Kindle** |
| `downloads/audio/`, `staging/` | Inspected ARM binaries and locally staged prototype; ignored, not hardware-executed |
| `scripts/`, `tests/` | Existing setup, inspection, privacy and test infrastructure; no further work planned |
| `.venv/`, `requirements-dev.txt` | Existing uv-managed Python environment and dependency pins |
| `artifacts/` | Local inspection reports, logs, screenshots and test results; ignored |
| `docs/` | Detailed lab, audio and inspection reports |

Source/documentation was pushed to `papidb/atai-kindle`, branch `main`, commit **`a69edd3`**. This handover is a subsequent local document, not included in that commit.

## What was actually tested

**Physical Kindle:** USB file access, firmware text, application-file presence checks, and device/backup content comparisons only. No application was launched; speakers, headphone output, Wi-Fi, sleep/wake and performance were not tested.

**macOS only:** EPUB/PDF rendering and saved progress; synthetic OPDS browsing/search/downloads; organisation/duplicate protection; public HTTPS catalogue parsing; cover/custom sleep-screen rendering; plugin loading/settings; audio controller/FIFO behavior using a test double; and native Mac FFmpeg decoding/seeking/speed checks.

Recorded results: **28 Python tests, 9 native KOReader checks and 6 Mac codec checks passed**. These results do not demonstrate Kindle operation. Downloaded ARM binaries received static inspection only.

## Outstanding dependencies—not scheduled work

- Establish an already-usable, supported application runtime on the physical device before considering deployment.
- Any application installation and physical-device verification require a new instruction from the owner.
- Kindle rendering, catalogue networking, organisation, progress persistence and screensavers remain unverified.
- Audible MP3/M4B playback, chapters, resume accuracy, speed quality, sleep timer, output routing, CPU/RAM and battery behavior remain unverified on Kindle.
- Standalone Z-Library discovery, boot autostart and audio during real sleep remain unverified.
- Historical decoder maintenance and redistribution/source-licence obligations remain unresolved for routine distribution.

Detailed evidence and limitations: [`docs/inspection-report.md`](docs/inspection-report.md), [`docs/audio.md`](docs/audio.md), [`docs/local-lab.md`](docs/local-lab.md). Earlier plans are historical, not authorisation to resume work.
