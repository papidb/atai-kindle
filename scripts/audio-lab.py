"""Inspect existing ARM binaries and validate codec fixtures on the Mac, not the Kindle."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import wave
from elftools.elf.elffile import ELFFile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "artifacts/audio"
FIXTURES = ROOT / "local/audio-fixtures"


def inspect(path):
    with path.open("rb") as stream:
        elf = ELFFile(stream)
        result = {"file": str(path.relative_to(ROOT)), "bytes": path.stat().st_size,
                  "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                  "class": elf.elfclass, "machine": elf.header.e_machine,
                  "flags": hex(elf.header.e_flags), "interpreter": None,
                  "needed": [], "arm_attributes": {}, "symbol_versions": []}
        for segment in elf.iter_segments():
            if segment.header.p_type == "PT_INTERP":
                result["interpreter"] = segment.get_interp_name()
        for section in elf.iter_sections():
            if section.name == ".dynamic":
                result["needed"] = [tag.needed for tag in section.iter_tags() if tag.entry.d_tag == "DT_NEEDED"]
            elif section.name == ".ARM.attributes":
                for subsection in section.iter_subsections():
                    for sub in subsection.iter_subsubsections():
                        for attr in sub.iter_attributes():
                            result["arm_attributes"][attr.tag] = attr.value
            elif section.name == ".gnu.version_r":
                for version, auxiliary in section.iter_versions():
                    result["symbol_versions"].extend(a.name for a in auxiliary)
        return result


def run(command):
    subprocess.run(command, check=True, timeout=45, stdout=subprocess.PIPE, stderr=subprocess.PIPE)


def codec_tests():
    ffmpeg = shutil.which("ffmpeg")
    ffprobe = shutil.which("ffprobe")
    if not ffmpeg or not ffprobe:
        raise SystemExit("Existing native Mac ffmpeg/ffprobe required; no global install performed")
    FIXTURES.mkdir(parents=True, exist_ok=True)
    metadata = FIXTURES / "chapters.ffmeta"
    metadata.write_text(";FFMETADATA1\ntitle=Touch Audio Fixture\nartist=Test Narrator\n" + "".join(
        f"[CHAPTER]\nTIMEBASE=1/1000\nSTART={n * 4000}\nEND={(n + 1) * 4000}\ntitle=Chapter {n + 1}\n" for n in range(3)))
    for extension, codec, bitrate in (("mp3", "libmp3lame", "64k"), ("m4b", "aac", "48k")):
        target = FIXTURES / ("sample." + extension)
        run([ffmpeg, "-y", "-v", "error", "-f", "lavfi", "-i", "sine=frequency=440:sample_rate=22050:duration=12",
             "-i", str(metadata), "-map_metadata", "1", "-map_chapters", "1", "-ac", "1", "-c:a", codec, "-b:a", bitrate, str(target)])
    tests = []
    for extension in ("mp3", "m4b"):
        source = FIXTURES / ("sample." + extension)
        probe = json.loads(subprocess.check_output([ffprobe, "-v", "error", "-show_chapters", "-show_streams", "-of", "json", str(source)]))
        audio = next(s for s in probe["streams"] if s["codec_type"] == "audio")
        if extension == "m4b":
            assert len(probe["chapters"]) == 3
            assert audio["codec_name"] == "aac"
        for speed in (1, 1.5, 2):
            destination = FIXTURES / f"decoded-{extension}-{speed}.wav"
            run([ffmpeg, "-y", "-v", "error", "-ss", "4", "-i", str(source), "-vn", "-af", f"atempo={speed}",
                 "-ar", "22050", "-ac", "1", "-c:a", "pcm_s16le", str(destination)])
            with wave.open(str(destination)) as wav:
                duration = wav.getnframes() / wav.getframerate()
            expected = 8 / speed
            assert abs(duration - expected) < 0.25, (extension, speed, duration)
            tests.append({"format": extension, "codec": audio["codec_name"], "speed": speed,
                          "seek_seconds": 4, "decoded_seconds": duration,
                          "expected_seconds": expected, "passed": True})
    return {"native_ffmpeg": ffmpeg, "native_version": subprocess.check_output([ffmpeg, "-version"], text=True).splitlines()[0],
            "note": "Native Mac FFmpeg codec/filter tests only; ARM binaries were inspected, not executed.", "tests": tests}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    binaries = [inspect(ROOT / "downloads/audio" / name) for name in ("mplayer-k5", "ffmpeg-legacy")]
    (OUT / "binary-inspection.json").write_text(json.dumps(binaries, indent=2))
    report = codec_tests()
    (OUT / "codec-tests.json").write_text(json.dumps(report, indent=2))
    print(json.dumps({"binaries": binaries, "codec_tests": report}, indent=2))
