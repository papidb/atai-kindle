# Local KOReader laboratory

## Goal
Run a reproducible desktop KOReader laboratory on this Mac without accessing or changing the Kindle. Keep all project-managed files inside this directory.

## Phases
- [x] Inspect host and upstream build documentation.
- [x] Provision project-local tools and pinned KOReader source.
- [x] Build and run the desktop emulator.
- [x] Test EPUB/PDF rendering, OPDS discovery/download, organisation, progress persistence, and sleep screens.
- [x] Document reproducible commands, results, and hardware limitations.
- [x] Research existing audio implementations and inspect actual ARM artifacts.
- [x] Develop and locally test a thin offline MPlayer controller, without deploying it.

## Decisions
- Do not install global Homebrew dependencies or use the private Kindle backup as a test corpus.
- Use redistributable/generated fixtures and a loopback OPDS fixture for deterministic tests; separately check a public catalog.
- Distinguish UI simulation from actual Kindle hardware emulation.

## Errors encountered
- Homebrew's Python is versioned, not linked as `/opt/homebrew/bin/python3`; replaced the initial environment using uv and the existing Python 3.14 executable.
- Autoconf provisioning required GNU m4, absent from PATH; added a project-local m4 build before autoconf.
- A provisioning script was edited while a previous invocation was active, causing that invocation to stop parsing; reran after syntax validation.
- GNU findutils publishes an xz archive rather than the assumed gzip archive; corrected the bootstrap archive format.
- Native KOReader compilation reached dependency builds but needed `flock FD`; added a small macOS BSD-flock adapter for the upstream build's inherited-descriptor locking.
- Framagit was unreachable for Lua-Spore 0.4.2. The build uses the same-version source archive from the author's LuaRocks publication, checksum-pinned by `prepare-source.py`; dependency acquisition is the only modified upstream recipe.

## Status
Native emulator builds and launches at 600x800/167 DPI. All 28 supporting Python tests, 9 native KOReader acceptance checks, and 6 native Mac audio decode/seek/speed checks pass. Four render/sleep-screen screenshots were checked for content and visually inspected. See `docs/local-lab.md` and `docs/audio.md` for scope and hardware limitations. Audio remains an experimental local prototype; no Kindle modifications or on-device application execution tests were performed.

## Read-only device inspection and independent follow-up
- [x] Check USB-visible firmware/application paths without modifying the Kindle.
- [x] Build a repeatable, privacy-preserving inspection and backup verification command.
- [x] Verify backup preservation and Git exclusions; report only aggregate results.
- [x] Continue local application configuration and failure-path tests if a supported runtime is not established.
- [x] Refresh verification results and write the completion/dependency report.

Initial inspection: firmware 5.3.7.3; no recognised KOReader, extensions, KUAL, or USB-network runtime paths were found. USB storage cannot conclusively reveal root-filesystem runtime state. Do not deploy applications based on this negative result.

Verified inspection: device and backup each contain 365 regular files. Four host-volume metadata files differ between the current volume and the original backup; there are no other content differences, added/missing files, or read failures. Both trees were unchanged during their before/after checks. No backup updates or on-device installs were performed. Local failure-path, inspection and privacy tests bring the Python suite to 28 passing tests; all 9 native checks pass, now including real plugin-loader discovery.

Completion report: `docs/inspection-report.md`. `bash scripts/verify-local.sh --public` passes end-to-end, including privacy, codec, syntax and shell checks. Current runtime readiness remains unestablished; outstanding physical-device work is listed in the report.
