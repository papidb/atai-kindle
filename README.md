# Kindle Touch standalone reader

Project for a 2011 Kindle Touch (K5), firmware 5.3.7.3. The original Kindle interface remains available; no firmware update or factory reset is planned.

## Safety and local data

- `backups/` contains private USB-volume backups and is excluded from Git. A USB backup is not a system image.
- `downloads/` and `staging/` contain third-party packages and are excluded from Git.
- Do not commit books, credentials, device identifiers, or personal metadata.
- Exit KOReader before connecting the Kindle to a computer via USB mass storage.

## Progress

- Confirmed device volume reports firmware `Kindle 5.3.7.3 (271528 002)`.
- Copied the entire USB-visible volume into `backups/Kindle-Touch-20261222-gB4DAx/`; a content-based rsync comparison reported no differences immediately after copying.
- **2026-12-22: jailbroken and running KOReader on the device.** KUAL, KOReader, the download-sorting patch, OPDS catalogues, cover sleep screen and the Touch Audio player are installed and tested on the Kindle. Install steps, firmware findings and open items: [on-device install and results](docs/device-setup.md).
- Native Mac KOReader emulator built and tested: EPUB/PDF, OPDS, automatic organisation, reading progress and sleep-screen rendering. See [local lab](docs/local-lab.md).
- Experimental lightweight offline audiobook controller implemented and locally tested, reusing existing MPlayer. Plays MP3 and M4B with chapters on the Kindle; long-session battery and sleep tests are pending. See [audio findings and limitations](docs/audio.md).
- Test results: **28 supporting Python tests, 9 native KOReader checks, 6 Mac audio decode/seek/speed checks passed**. These are not Kindle hardware tests.
- Before the jailbreak, read-only inspection found no usable runtime in USB-visible application paths. See the [inspection and dependency report](docs/inspection-report.md) (historical).

## References

- [KOReader source and releases](https://github.com/koreader/koreader): original Kindle Touch uses the `koreader-kindle` package family.
- [Upstream emulator build guide](https://github.com/koreader/koreader/blob/v2026.07.1/doc/Building.md).
- [On-device install and results](docs/device-setup.md).
- [Pre-jailbreak inspection](docs/inspection-report.md).
- [Z-Library KOReader plugin](https://github.com/ZlibraryKO/zlibrary.koplugin)
- [LARK audiobook player](https://github.com/kbarni/LARKPlayer); exact Touch compatibility remains unverified.
