"""Download checksum-pinned candidates and stage a local prototype. Never deploys."""
from pathlib import Path
import hashlib
import json
import shutil
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
manifest = json.loads((ROOT / "audio/dependencies.json").read_text())
downloads = ROOT / "downloads/audio"
downloads.mkdir(parents=True, exist_ok=True)
for name, entry in manifest.items():
    destination = downloads / name
    if not destination.exists():
        data = urllib.request.urlopen(entry["url"], timeout=45).read()
        assert hashlib.sha256(data).hexdigest() == entry["sha256"], name
        destination.write_bytes(data)
    assert destination.stat().st_size == entry["bytes"]
    assert hashlib.sha256(destination.read_bytes()).hexdigest() == entry["sha256"], name

stage = ROOT / "staging/touch-audio.koplugin"
stage.mkdir(parents=True, exist_ok=True)
for path in (ROOT / "audio/touch-audio.koplugin").iterdir():
    if path.is_file():
        shutil.copyfile(path, stage / path.name)
(stage / "bin").mkdir(exist_ok=True)
shutil.copyfile(downloads / "mplayer-k5", stage / "bin/mplayer")
(stage / "bin/mplayer").chmod(0o755)
shutil.copyfile(ROOT / "audio/dependencies.json", stage / "DEPENDENCIES.json")
shutil.copyfile(ROOT / "audio/LICENSE", stage / "LICENSE.controller")
(stage / "PROTOTYPE.txt").write_text(
    "LOCAL RESEARCH PROTOTYPE; NOT VERIFIED ON KINDLE HARDWARE.\n"
    "No installer or firmware modification is provided.\n"
    "The embedded MPlayer binary is GPL software, separate from the controller license.\n"
    "Upstream: https://mplayerhq.hu/ ; source family: MPlayer 1.0rc4.\n"
    "Do not redistribute this staged binary without meeting its corresponding-source obligations.\n")
print(stage)
print("Prepared locally only. No files copied to a Kindle.")
