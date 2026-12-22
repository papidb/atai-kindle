# Lightweight offline audio for the original Kindle Touch

Research and local tests: **2026-12-22**. Target: D01200 / K5 / original Touch, firmware 5.3.7.3. No Kindle files or firmware were changed.

## Outcome

A small **experimental KOReader frontend over an existing Touch-compatible MPlayer** is implemented in `audio/touch-audio.koplugin/`. It does not reimplement decoding. It provides local MP3/M4B selection, engine-reported position, chapter commands, resume state, 0.75–2x speed, and a sleep timer.

The prototype is **not hardware-verified or ready to call a complete audiobook solution**. Native M4B chapter handling, sound output, accurate seeking, pitch-preserving speed, power transitions and resource consumption still require the actual Touch. The Mac tests establish controller/protocol behavior, not successful ARM execution.

## Existing implementation comparison

| Candidate | Exact Touch evidence | Strengths | Remaining limitations |
|---|---|---|---|
| [Buck](https://github.com/Bill13579/buck) | Author explicitly reports full testing on Kindle Touch and ships `buck-k5` | Existing K5 MPlayer binary, music browser, hardware precedent | Music-oriented; requested audiobook state/timer workflow is not documented |
| [MPlayer Touch frontend](https://www.mobileread.com/forums/showthread.php?t=170213) | Original Touch-specific community thread | ALSA/local audio precedent; existing playback engine | Historical software, sparse audiobook UI |
| [LARK 2.8.1](https://github.com/kbarni/LARKPlayer/releases/tag/2.8.1) | No exact Touch test found; documentation establishes PW2 soft-float and low-resolution support | MP3/AAC M4B, bookmarks, chapters, listening history | PW2 compatibility is not K5 compatibility; speed is not established; GTK/GStreamer/library requirements need checking |
| [Read-Along 0.6.25](https://github.com/stradichenko/audiobook.koplugin/releases/tag/v0.6.25) | Explicit legacy Touch implementation, not an independent successful Touch test located here | Feature-rich KOReader UI; static legacy FFmpeg; chapters, speed and sleep features | Whole release ~180 MB compressed with unrelated TTS/platform assets; generic backend detection and process handling must be evaluated on K5 |
| **This prototype** | No hardware test | Reuses existing MPlayer; small controller, one player process, engine-reported position | New integration/UI is experimental; old decoder security and hardware behavior remain open |

Upstream source inspection also found broad process cleanup in Read-Along's generic FFmpeg route (`killall` across decoder names). This does not prove a vulnerability, but it is a reason not to transplant that backend unchanged into a small dedicated controller.

## Binary architecture actually inspected

Full machine-readable results: `artifacts/audio/binary-inspection.json`.

### Buck's K5 MPlayer

- Exact embedded version string: **MPlayer 1.0rc4-4.4.5**.
- **8,588,844 bytes**; ELF32, ARM EABI5, ARMv6-era CPU attributes, VFPv2.
- Dynamic interpreter **`/lib/ld-linux.so.3`**; not the modern armhf loader.
- Required libraries: `libasound.so.2`, `libdl.so.2`, `libpthread.so.0`, `libm.so.6`, `libgcc_s.so.1`, `libc.so.6`.
- Symbol versions include `GLIBC_2.4` and ALSA 0.9 variants.
- Binary contains `speed_set`, `seek_chapter`, chapter-property and `scaletempo` names.

These results are architecturally consistent with the old Touch and corroborate Buck's hardware report. **String presence is not a runtime feature test**, and dependencies were not compared against a live device filesystem.

### Read-Along's legacy FFmpeg alternative

- **1,750,508 bytes**, ELF32 ARMv7-A, VFPv3-D16, **static**, no ELF interpreter and no dynamic-library dependencies.
- Its build recipe pins FFmpeg **7.0.2**, disables networking and selects MP3/AAC decoding, PCM output, `atempo`, volume and resampling filters.
- **Important correction:** despite the upstream prose calling it soft-float-era compatible, the inspected binary has the **hard-float/VFP argument ABI flag**. A self-contained static executable can use that internally without loading Kindle hard-float shared libraries. The flag alone therefore does not establish incompatibility—or prove compatibility. CPU instructions and kernel syscalls still need execution testing.
- This is a promising smaller fallback (`FFmpeg → existing ALSA aplay`), but uses two processes and needs its own clock/seek/suspend integration. It is **not** the backend of this prototype.

Pinned URLs, sizes and SHA-256 values are in `audio/dependencies.json`. Local hashes pin the inspected artifacts; they are not a substitute for independent publisher signatures.

## Implemented behavior

- **Offline only:** local absolute `.mp3` and `.m4b` paths; no downloads, account, server or streaming.
- **Playback:** existing MPlayer slave interface with ALSA output and no video/cache/console UI.
- **Position:** query `get_time_pos`; do not invent media progress from elapsed wall time.
- **Resume:** per-file position and speed through KOReader's LuaSettings. Moving/renaming a file changes its identity in this prototype.
- **Speed:** 0.75, 1, 1.25, 1.5, 1.75 and 2x. MPlayer's existing `scaletempo` filter is requested, with a reduced search window. Audible quality and CPU cost are unmeasured on K5.
- **Chapters:** native `chapter`/`chapters` properties and `seek_chapter`. Controls work only if the decoder reports chapters. Not every M4B has compatible chapter metadata; single-file MP3 chapter support is **not promised**. A multi-file audiobook playlist is not implemented.
- **Sleep timer:** 5/15/30/60-minute UI choices; controller supports up to 120 minutes. Normal expiry stops and saves. Expected timing granularity is the 2-second controller tick, not a hard real-time guarantee.
- **Suspend/exit:** save and stop. No surprise automatic speaker playback after wake.
- **Process control:** nonblocking FIFO commands; verify the unique FIFO token before signalling a PID. No broad killall/pkill.
- **Power:** while playing, use existing KOReader autosuspend coordination and Kindle timeout-reset interface. Release the shared keep-awake state on pause/stop/suspend. This is not validated against native power management yet.

## Why it should be relatively light

- Controller/plugin source is approximately 15 KB, plus an existing ~8.6 MB decoder. File size is **not** a RAM measurement.
- One decoder/output process, rather than a TTS engine, inference model, server or transcoding daemon.
- No decoding to a whole-book WAV file; no preconversion required.
- Two-second protocol polling; no periodic e-ink progress redraw. Status redraws on user action.
- Settings checkpoints at most every 30 seconds during steady playback, plus explicit state changes/stop. On an abrupt failure, up to approximately 30 seconds of the most recently confirmed progress may be lost.
- Only the latest session diagnostic log is retained.

For new, legally obtained speech recordings, mono 22.05/24 kHz MP3 at 48–64 kb/s or AAC around 32–48 kb/s are reasonable starting points. Do not re-encode existing files solely on this recommendation; real CPU and sound-quality measurements should decide. The prototype does not require or perform conversion.

## What passed locally

1. **Controller tests:** pause/resume, media position, chapter bounds, speed validation, sleep deadline/cancellation/paused expiry, sparse checkpoint writes, rejection of remote/invalid paths, malformed state/metadata, rejected commands, launch cleanup, EOF retention, startup/save/load failures and persistence restored in a separate LuaJIT process.
2. **Real FIFO integration against a test double:** launch/query/seek/chapter/speed/shutdown messages. The test double does **not** decode audio.
3. **Native KOReader integration:** plugin is discovered and loaded through the real plugin loader, registers its menu, and persists position/speed using the real LuaSettings implementation with a substituted playback backend. The configured Mac profile also loads the frontend without an ARM decoder. No ARM process is launched.
4. **Six native Mac FFmpeg checks:** MP3 and AAC-in-M4B, seek from 4 seconds, decode at 1/1.5/2x. Output duration matched expectations within 0.25 seconds. The generated M4B has three chapters, verified by ffprobe.
5. **Static ELF inspection:** both downloaded ARM binaries and dependencies/CPU attributes as reported above.

Native Mac FFmpeg is **9.1**, not the old K5 MPlayer nor the downloaded ARM FFmpeg 7.0.2. Its successful decode tests cannot certify those binaries.

## Reproduce locally

After the local KOReader lab setup:

```sh
UV_CACHE_DIR="$PWD/local/cache/uv" uv pip sync --python .venv/bin/python requirements-dev.txt
UV_CACHE_DIR="$PWD/local/cache/uv" uv run --no-project --python .venv/bin/python scripts/prepare-audio.py
UV_CACHE_DIR="$PWD/local/cache/uv" uv run --no-project --python .venv/bin/python scripts/audio-lab.py
UV_CACHE_DIR="$PWD/local/cache/uv" uv run --no-project --python .venv/bin/python -m pytest tests/test_audio.py -v
UV_CACHE_DIR="$PWD/local/cache/uv" uv run --no-project --python .venv/bin/python scripts/test-emulator.py
```

The preparation script produces `staging/touch-audio.koplugin/` **inside this folder only**. It does not install anything or modify firmware. Binaries, generated media and private state are excluded from Git. Do not redistribute staged decoder binaries without satisfying their own source/license obligations.

## Hardware acceptance still required

- Start quietly through both speaker and headphone jack; verify volume and routing.
- Play trusted MP3 and AAC M4B; verify chapters and the exact resumed *audible* position.
- Test 0.75–2x under CPU load and measure RSS/CPU at 1x versus scaled speed.
- Test pause, screen sleep/wake, manual suspend, timer expiry, application exit and repeated restarts; confirm no orphan decoder and keep-awake state restoration.
- Measure actual battery draw; the Mac cannot predict it.
- Test file-not-found, unsupported codec, malformed input, decoder failure and low storage.

The MPlayer build is very old. Keep it offline and prefer trusted audio files; do not treat it as a security-maintained general media parser. A current, reproducible, hardware-tested legacy decoder build would be preferable before routine long-term use.

## Source references

- [Buck Touch support and binary](https://github.com/Bill13579/buck/tree/68c48986bfca3baa8ad97ca611a7f27b1437b76f/buck-k5)
- [MPlayer command protocol](https://github.com/pigoz/mplayer-svn/blob/master/DOCS/tech/slave.txt)
- [MPlayer tempo/speed documentation](https://www.mplayerhq.hu/DOCS/man/en/mplayer.1.html)
- [Read-Along legacy architecture](https://github.com/stradichenko/audiobook.koplugin/blob/v0.6.25/docs/PLATFORM_AUDIO.md#legacy-speaker-kindles-2007-2011)
- [Legacy FFmpeg build recipe](https://github.com/stradichenko/audiobook.koplugin/blob/v0.6.25/cross-build-ffmpeg-legacy.nix)
- [LARK feature documentation](https://github.com/kbarni/LARKPlayer/tree/2.8.1)
