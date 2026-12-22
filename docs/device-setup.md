# Kindle Touch: on-device install and results

Date: **2026-12-22**. Device: Kindle Touch D01200 (K5, `KindleTouch` in KOReader), firmware **5.3.7.3**.
This replaces the "no runtime" state in [inspection-report.md](inspection-report.md) and [HANDOVER.md](../HANDOVER.md).

## What is installed

| Component | Source | Notes |
|---|---|---|
| Jailbreak | `kindle-5.4-jailbreak.zip` from kindlemodding.org (NiLuJe K5 JailBreak 5.0.x–5.4.4.2), SHA-256 `b4bb064d…1824` | The kindlemodding.org finder lists it as the only jailbreak for the Touch on 5.3.7.3. Installed through Settings → Update Your Kindle. Its `developer.keystore` (2026-05-27) avoids the "contact the developer" KUAL error. |
| KUAL | `KUAL-KDK-2.0.azw2` from NiLuJe's `KUAL-v2.7.37-gfcb45b5-20250419.tar.xz`, SHA-256 `40c4b687…4135` | The Touch needs **KDK-2.0**. KDK-1.0 (the file linked on kindlemodding's KUAL page) gives "The item you attempted to open is incompatible". |
| MRPI | `kual-mrinstaller-1.7.N-r19303.zip`, SHA-256 `aa564dd3…e996` | Installed, not used yet. |
| KOReader | `koreader-kindle-v2026.07.1.zip`, SHA-256 `1fa9cc27…7a1d` | Started from KUAL. |
| Universal hotfix | Not installed | Only needed to keep the jailbreak across OTA updates; 5.3.7.3 is the last firmware. |

NiLuJe's snapshot files are on `storage.gra.cloud.ovh.net/.../mr-public/`. mobileread.com did not answer from this network.

## KOReader configuration on the device

- `home_dir`, `download_dir` and `atai_library_root`: `/mnt/us/documents`. OPDS downloads are renamed to `<Title> - <Author>.<ext>` directly in `documents` by `extensions/2-atai-organise-downloads.lua` + `organiser.lua` (installed in `koreader/patches/`).
- OPDS catalogues: Standard Ebooks and Project Gutenberg. Both returned HTTP 200 from the Kindle through KOReader's own TLS stack.
- Sleep screen: book cover, no message.
- SSH: `SSH_autostart` and `SSH_key_only_auth` on. Key in `koreader/settings/SSH/authorized_keys`. Port 2222.
- Z-Library plugin v1.0.72 (`zlibrary_plugin_v1.0.72.zip`, SHA-256 `653cce5a…6ce6d`, AGPL-3.0): downloads to `/mnt/us/documents` with author folders off; it names files `<Title> - <Author>.<ext>` itself. Credentials are entered on the device only.
- Library layout: flat. The 17 books that calibre had filed in author folders were moved to `documents/` with their Amazon `.sdr` sidecars (names unchanged except ` - Unknown` removed), and 47 macOS `._*` AppleDouble files were deleted.
- Audio: `touch-audio.koplugin` with Buck's K5 MPlayer in `koreader/plugins/`. Test files are in `/mnt/us/audiobooks/`; the KOReader file browser does not list audio files, so open them through Touch Audio → Open MP3 or M4B….
- Backup of the first-run `settings.reader.lua`: `local/device-snapshots/` (ignored by Git).

## LibriVox

`audio/librivox.koplugin` (menu: search tab → LibriVox audiobooks) searches the Internet Archive collection `librivoxaudio` by title or creator, sorted by downloads. It prefers the chaptered M4B "Audiobook" files and falls back to the 64 kb/s MP3 sections. Files go to `/mnt/us/audiobooks` as `<Title> - <Author>.m4b`, or a `<Title> - <Author>/` folder for several parts. `fetch.lua` downloads in a separate KOReader LuaJIT process with KOReader's TLS stack, follows the archive.org redirect, writes `.part` files and resumes with HTTP Range. While it runs, the plugin keeps the device from suspending. Measured on the Kindle: a 22 MB file in 88 s (about 250 KB/s), downloader RSS under 3 MB, available memory never below 127 MB, checksum identical.

## Firmware facts found on the device

| Fact | Effect | Handling |
|---|---|---|
| Firewall `INPUT` policy DROP; iptables 1.3.8; the SSH plugin's `-m conntrack` rule never gets added (`Bad rule` on delete) | SSH port 2222 is closed | `extensions/2-atai-kindle-network.lua` inserts a plain ACCEPT for 2222 at the top of INPUT/OUTPUT every 15 s while KOReader runs |
| Wi-Fi power management on (`AR6000`) | Device misses incoming ARP | Same patch runs `iwconfig wlan0 power off` |
| BusyBox 1.17.1: no `grep -E`, no `pkill -P`, no `paste` | Stock SSH stop never signals dropbear; the toggle hangs | `extensions/2-atai-ssh-stop.lua` replaces `SSH:stopPlugin` |
| `/mnt/us` is `fuse.fsp` | `mkfifo` fails there ("Could not create player FIFO") | Touch Audio puts its FIFO in `/tmp/touch-audio-run` on Kindle |
| `/tmp` is `/var/tmp` on a 32 MB tmpfs shared with `/var` (RAM) | A 16 MB test download into `/tmp` filled `/var`; `cvm` hit the OOM killer and the Kindle framework restarted (kernel uptime unchanged) | Never write large files to `/tmp`; LibriVox downloads go to `/mnt/us/audiobooks`, only small status files use `/tmp` |
| 3G modem link `ppp0` is up | Only host routes for two Amazon IPs; the default route is `wlan0` | None needed |
| Audio: WM8962 codec, `audioServer`, GStreamer 0.10 with `mfw_mp3decoder`/`mfw_aacdecoder` | Speaker and headphone work through ALSA; the codec registers during MPlayer/GStreamer playback match Amazon's player | MPlayer software volume set to 100; quiet sources need a louder file |

## Verified on the device

- KOReader runs, opens EPUB/PDF, OPDS catalogues load over HTTPS.
- MPlayer 1.0rc4 (SHA-256 `40e97fdf…fa45`) runs on the device: MP3 (mp3lib) and AAC M4B (faad), 3 M4B chapters read, `scaletempo` 1.5× runs.
- Touch Audio: playback through the speaker (heard by the owner), position reported every 2 s, chapter index advances, end of file detected and saved.
- A finished book now plays again from the start (it previously resumed in the last second). Covered by `tests/audio_controller.lua`.

## Not yet verified

- Long real audiobooks: battery draw, CPU at 1.5–2×, behaviour over an hour, screen sleep during playback.
- Z-Library plugin (needs the owner's account).
- OPDS download and filing of a real book on the device (catalogue access is verified; the filing code is tested only in the emulator).

## Home-network note

The Kindle and the Mac reach each other only when both use the same access point. With the Kindle on the upstairs Tozed AP and the Mac on the MikroTik's own Wi-Fi, the Mac's SYNs reach the Kindle (counted by iptables) but the Kindle's replies never arrive, and a ping from the Kindle to the Mac fails while a ping to the router works. The MikroTik is a plain bridge (no isolation, `use-ip-firewall=false`). Internet access from the Kindle is not affected.

## System image

`backups/Kindle-Touch-system-20261222/` (ignored by Git) holds the first 478 MiB of `/dev/mmcblk0`: bootloader area, kernel, `mmcblk0p1` (rootfs), `p2` (diags) and `p3` (`/var/local`). `p4` is the USB-visible user storage, already in the USB backup. `p3` was mounted read-write while it was read, so its copy is a live snapshot.
