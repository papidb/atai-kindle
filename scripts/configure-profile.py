"""Create the opt-in local lab profile. Never overwrites an existing user profile."""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
profile = ROOT / "local/profile"
for folder in (profile / "patches", profile / "settings", profile / "plugins", ROOT / "local/library", ROOT / "local/inbox"):
    folder.mkdir(parents=True, exist_ok=True)
for name in ("organiser.lua", "2-atai-organise-downloads.lua"):
    shutil.copyfile(ROOT / "extensions" / name, profile / "patches" / name)
audio = profile / "plugins/touch-audio.koplugin"
audio.mkdir(exist_ok=True)
for source in (ROOT / "audio/touch-audio.koplugin").glob("*.lua"):
    destination = audio / source.name
    if destination.exists() and destination.read_bytes() != source.read_bytes():
        raise SystemExit("An existing local audio plugin differs; refusing to overwrite it")
    if not destination.exists():
        shutil.copyfile(source, destination)
# Do not place an ARM decoder in the Mac profile. Playback stays hardware-gated.
settings = {
    "language": "en", "download_dir": str(ROOT / "local/inbox"),
    "lastdir": str(ROOT / "local/library"), "home_dir": str(ROOT / "local/library"),
    "atai_library_root": str(ROOT / "local/library"),
    "screensaver_type": "cover", "screensaver_show_message": False,
    "screensaver_document_cover": str(ROOT / "local/fixtures/voyage.epub"),
    "screensaver_dir": str(ROOT / "local/fixtures"),
}
def write_if_absent(path, content):
    if not path.exists():
        path.write_text(content)

write_if_absent(profile / "settings.reader.lua", "return {\n" + "".join(f"[{json.dumps(k)}] = {str(v).lower() if isinstance(v, bool) else json.dumps(v)},\n" for k, v in settings.items()) + "}\n")
write_if_absent(profile / "settings/opds.lua", '''return { servers = {
{ title = "ATAI local test catalog", url = "http://127.0.0.1:8765/opds" },
{ title = "Standard Ebooks", url = "https://standardebooks.org/feeds/opds" },
{ title = "Project Gutenberg", url = "https://www.gutenberg.org/ebooks/search.opds/" },
} }\n''')
print(profile)
