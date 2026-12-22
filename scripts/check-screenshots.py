"""Check screenshot geometry and nonblank content; human inspection is still useful."""
from pathlib import Path
import json
from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[1]
results = []
for name in ("epub-page5.png", "pdf-page2.png", "sleep-cover.png", "sleep-custom.png"):
    path = ROOT / "artifacts" / name
    with Image.open(path) as image:
        assert image.size == (600, 800), (name, image.size)
        gray = image.convert("L")
        assert ImageStat.Stat(gray).stddev[0] > 10, f"Blank screenshot: {name}"
        results.append({"name": name, "size": list(image.size), "stddev": ImageStat.Stat(gray).stddev[0]})
with Image.open(ROOT / "artifacts/sleep-cover.png") as cover, Image.open(ROOT / "artifacts/sleep-custom.png") as custom:
    assert ImageChops.difference(cover.convert("RGB"), custom.convert("RGB")).getbbox(), "Sleep modes unexpectedly identical"
(ROOT / "artifacts/screenshot-checks.json").write_text(json.dumps(results, indent=2))
print("4 nonblank 600x800 screenshots; distinct cover and custom sleep screens")
