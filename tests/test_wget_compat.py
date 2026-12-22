"""Validate build-tool argument translation without making network requests."""
from pathlib import Path
import runpy
import subprocess
import sys
import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/wget-compat.py"


def invoke(monkeypatch, args):
    calls = []
    monkeypatch.setattr(sys, "argv", [str(SCRIPT)] + args)
    monkeypatch.setattr(subprocess, "call", lambda command: calls.append(command) or 0)
    with pytest.raises(SystemExit) as exit:
        runpy.run_path(str(SCRIPT), run_name="__main__")
    return exit.value.code, calls


def test_make_download(monkeypatch):
    code, calls = invoke(monkeypatch, ["--no-verbose", "--progress=dot:giga", "--show-progress", "-O", "archive.tar.gz", "https://example.org/source.tar.gz"])
    assert code == 0
    assert calls[0][-3:] == ["--output", "archive.tar.gz", "https://example.org/source.tar.gz"]
    assert "--fail" in calls[0] and "--location" in calls[0]


def test_cmake_download(monkeypatch):
    code, calls = invoke(monkeypatch, ["--connect-timeout=15", "--dns-timeout=10", "--read-timeout=10", "--tries=1", "--output-document=archive.tar.gz", "https://example.org/source.tar.gz"])
    assert code == 0 and "archive.tar.gz" in calls[0]


@pytest.mark.parametrize("args", [["--unexpected"], ["-O", "file"], ["https://a.example", "https://b.example"]])
def test_reject_unsupported_input(monkeypatch, args):
    code, calls = invoke(monkeypatch, args)
    assert isinstance(code, str)
    assert not calls
