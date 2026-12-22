# Local KOReader laboratory

This laboratory targets the shared KOReader application, not the Kindle firmware. It never reads or writes `/Volumes/Kindle` and never uses the private backup.

## Host and version

- Apple Silicon macOS; Xcode command-line tools must already be available.
- KOReader tag **v2026.07.1**, commit `9192014d8bd82a91dc1012473be0f238dedfdb54`.
- Native macOS ARM64 desktop build using upstream's SDL emulator.
- Window dimensions: **600 x 800**, **167 DPI**, matching the original Touch's display geometry.
- Python dependencies are managed using **uv**, in `.venv`; caches are under `local/cache`.
- GNU build tools are installed under `local/tools`, not in the system or Homebrew prefix. Existing Homebrew bash, gettext, SDL and Python may be used read-only.
- The pinned build's small wget option subset is adapted to macOS curl by `scripts/wget-compat.py`; upstream still performs its own dependency checksum validation.
- `scripts/flock-fd.c` supplies upstream's inherited-descriptor locking on macOS. Lua-Spore 0.4.2 is acquired from the author's checksum-pinned LuaRocks source package because Framagit was unreachable; `prepare-source.py` changes only that dependency acquisition recipe.
- Upstream tags v2026.07.1 and v2026.07.2 resolve to the **same commit**. The built banner may therefore report v2026.07.2; the source pin remains the commit above.

## Reproduce setup

From this repository root:

```sh
bash scripts/setup-lab.sh
```

The initial build downloads source dependencies and compiles native code. This may take several minutes. Do not move the repository while a build is active: locally compiled tools contain absolute prefix paths.

## Interactive emulator

```sh
uv run --no-project --python .venv/bin/python scripts/fixtures.py
uv run --no-project --python .venv/bin/python scripts/configure-profile.py
uv run --no-project --python .venv/bin/python scripts/catalog.py
```

Keep the catalog process open. In a second terminal:

```sh
bash scripts/run-emulator.sh
```

Open the OPDS catalog from KOReader's file browser, then choose **ATAI local test catalog**. Search for `voyage`, download the EPUB, and choose Read now. The profile also includes the public Standard Ebooks and Project Gutenberg catalogs.

The local fixture server binds **127.0.0.1 only**. It is a test fixture, not an everyday self-hosted library requirement. A real Kindle cannot reach the Mac's loopback address. Public catalogs do not require this server.

The upstream emulator maps **F2** to power/sleep simulation. This draws the sleep screen but does not exercise Kindle electrical suspend.

## Automated tests

```sh
uv run --no-project --python .venv/bin/python -m pytest tests -v
uv run --no-project --python .venv/bin/python scripts/test-emulator.py --public
uv run --no-project --python .venv/bin/python scripts/check-screenshots.py
```

The Python suite checks the test server contract. The Lua integration suite executes the actual KOReader frontend and native rendering libraries, using upstream's headless framebuffer test mode. It exercises rendering, OPDS HTTP requests and downloads, automatic organisation, real document sidecars, and sleep-screen widgets. Persistence is checked by starting a second LuaJIT process, not just reading back an in-memory setting.

Generated logs, JSON results and PNG screenshots are in `artifacts/`. Each integration invocation retains an isolated test directory under `local/test-run-*`.

The complete independent verification can also be run with `bash scripts/verify-local.sh --public`. This command does not access the Kindle volume.

`configure-profile.py` also places the Touch Audio frontend in the local profile's ordinary `plugins/` directory without an ARM decoder. Its source is loaded by the emulator, but physical playback is deliberately model-gated. Existing differing local plugin files are not overwritten.

### Verified results, 2026-12-22

- **28 Python tests passed**, including local OPDS browse/search/download/integrity checks, the download adapter, audio controller/protocol/failure checks, read-only inspection and Git privacy checks.
- **9 native KOReader checks passed:** EPUB rendering, PDF rendering, local OPDS operations, download organisation/duplicates/state preservation, cover/custom sleep screens, separate-process EPUB and PDF progress, audio menu/LuaSettings integration, and public HTTPS OPDS parsing.
- **4 nonblank 600x800 PNGs checked and visually inspected:** `epub-page5.png`, `pdf-page2.png`, `sleep-cover.png`, `sleep-custom.png` under `artifacts/`.
- The interactive launcher was smoke-tested with SDL's dummy video driver. It loaded the audio frontend, opened the EPUB and shut down cleanly under the test timeout. This is an application launch test, not a person testing touch interaction in a visible window.
- Local download content was checked byte-for-byte. The public Standard Ebooks HTTPS check establishes catalog access/parsing, not a public-site book download or Kindle network compatibility.
- Audio's six separate Mac codec tests and their limitations are described in [audio.md](audio.md).

## Automatic organisation

`extensions/2-atai-organise-downloads.lua` is an opt-in user patch for the pinned OPDS plugin. It files successful new EPUB/PDF downloads under:

```text
local/library/Author/Title.epub
local/library/Author/Title.pdf
```

The destination comes from embedded ebook metadata, not untrusted directory names in catalog links. It sanitises path components, bounds their length, leaves destination collisions untouched, and refuses to move books with existing adjacent sidecars. The download callback receives the final path so Read now opens the organised book.

It does not reorganise an existing collection, integrate Z-Library downloads, watch arbitrary folders, or move existing reading progress. It relies on KOReader's internal OPDS API; retest before changing the upstream version. No credentials are required or stored by this patch.

`configure-profile.py` copies this patch to the **local emulator profile only**. It does not overwrite an existing settings file.

## Hardware-specific limitations

| Area | What this lab can establish | What requires the Kindle |
|---|---|---|
| EPUB/PDF | Layout, text, graphics and navigation through native engines | Actual page-turn latency, large-book memory limits, ghosting and touch coordinates |
| Catalogs | Mac network access, OPDS parsing, HTTP/TLS and downloads | Old Wi-Fi stack/router compatibility, device clock and certificates, device network behavior |
| Organisation | Embedded metadata extraction and filesystem workflow | FAT32-specific behavior, on-device paths and performance |
| Progress | Saving and loading actual sidecars across processes | Behavior during forced power loss, suspend and storage faults |
| Sleep screens | Book-cover extraction, image scaling and widget rendering | Stock-interface races, Special Offers restrictions, framebuffer updates and real sleep/wake |
| Audio | Controller/protocol tests, menu/settings integration, native Mac codecs; see [audio.md](audio.md) | ARM decoding, chapters/seeking, Touch ALSA routing, speakers, jack, resource consumption and actual power transitions |
| Battery | No meaningful battery prediction | Real current consumption, aging battery condition and radio usage |
| Startup | Desktop app launch only | Kindle boot services and launchers |

The Mac's RAM and CPU are not the Kindle's 256 MB/single-core environment. Resizing the window is **not** hardware emulation. Successful Mac HTTPS requests do not prove Kindle HTTPS compatibility.

## References

- [Upstream build guide](https://github.com/koreader/koreader/blob/v2026.07.1/doc/Building.md)
- [Data storage and KO_HOME](https://github.com/koreader/koreader/blob/v2026.07.1/datastorage.lua)
- [Upstream test framebuffer setup](https://github.com/koreader/koreader/blob/v2026.07.1/spec/unit/commonrequire.lua)
- [OPDS implementation](https://github.com/koreader/koreader/blob/v2026.07.1/plugins/opds.koplugin/opdsbrowser.lua)
- [Sleep-screen implementation](https://github.com/koreader/koreader/blob/v2026.07.1/frontend/ui/screensaver.lua)
- [Exact Touch firmware display-race report](https://github.com/koreader/koreader/issues/13997)
