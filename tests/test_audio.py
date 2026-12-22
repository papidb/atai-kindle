from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
LUAJIT = "/opt/homebrew/bin/luajit"


def test_audio_controller_and_process_persistence(tmp_path):
    # pytest's basetemp is set inside the project by the documented command.
    for phase in ("test", "resume"):
        subprocess.run([LUAJIT, str(ROOT / "tests/audio_controller.lua"), str(ROOT), str(tmp_path), phase], check=True, timeout=10)


def test_mplayer_slave_protocol(tmp_path):
    env = os.environ | {"PATH": str(ROOT / ".venv/bin") + ":" + os.environ["PATH"]}
    subprocess.run([LUAJIT, str(ROOT / "tests/audio_protocol.lua"), str(ROOT), str(tmp_path)], env=env, check=True, timeout=15)


def test_audio_failure_paths():
    subprocess.run([LUAJIT, str(ROOT / "tests/audio_failure_paths.lua"), str(ROOT)], check=True, timeout=10)


def test_librivox_helpers():
    subprocess.run([LUAJIT, str(ROOT / "tests/librivox.lua"), str(ROOT)], check=True, timeout=10)
