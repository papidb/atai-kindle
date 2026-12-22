"""Use the author's same-version LuaRocks source package when Framagit is unreachable."""
from pathlib import Path
from zipfile import ZipFile
import hashlib
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
rock = ROOT / "downloads/lua-spore-0.4.2-1.src.rock"
if not rock.exists():
    rock.write_bytes(urllib.request.urlopen("https://luarocks.org/manifests/fperrad/lua-spore-0.4.2-1.src.rock", timeout=30).read())
assert hashlib.sha256(rock.read_bytes()).hexdigest() == "ac894bcfd8447ae2fdcfe8a300985503c69e060566576afcf7410dc7b0ed6ec6"
with ZipFile(rock) as z:
    data = z.read("lua-spore-0.4.2.tar.gz")
archive = ROOT / "downloads/lua-spore-0.4.2.tar.gz"
archive.write_bytes(data)
assert hashlib.sha256(data).hexdigest() == "15d851238abd2243a797d90d5e7f99687f084b63fe5e873131cfddbf4f95e88a"
cmake = ROOT / "vendor/koreader/base/thirdparty/lua-Spore/CMakeLists.txt"
text = cmake.read_text()
old = "DOWNLOAD GIT 0.4.2\n    https://framagit.org/fperrad/lua-Spore"
new = f'DOWNLOAD URL b285fb5b86deac030ccffb4c264d2127\n    "{archive.as_uri()}"'
if old in text:
    cmake.write_text(text.replace(old, new))
elif new not in text:
    raise SystemExit("Unexpected Lua-Spore build recipe; not overwriting it")
print("Lua-Spore 0.4.2: pinned author-published LuaRocks source archive")
