"""Fail closed on common private-data hazards in tracked or candidate Git files."""
from pathlib import Path
from collections import Counter
import json
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PRIVATE_ROOTS = {"backups", "downloads", "staging", "vendor", "local", "artifacts", ".venv", "private", "device-state"}
MEDIA = {".epub", ".mobi", ".azw", ".azw2", ".azw3", ".pdf", ".mp3", ".m4b", ".m4a", ".aac", ".wav", ".ogg", ".flac", ".png", ".jpg", ".jpeg", ".sqlite", ".db"}
SECRETS = (
    ("private_key", re.compile(rb"^-----BEGIN (?:RSA |EC |OPENSSH |DSA |ENCRYPTED )?PRIVATE KEY-----\s*$", re.M)),
    ("cloud_access_key", re.compile(rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b")),
    ("possible_device_serial", re.compile(rb"\bB0[0-9A-F]{14}\b", re.I)),
    ("credential_literal", re.compile(rb'''(?i)\b(?:password|passwd|api[_-]?key|access[_-]?token|refresh[_-]?token|client[_-]?secret)\b\s*[:=]\s*["']([^"'\r\n]{8,})["']''')),
)


def classify(relative, data):
    path = Path(relative)
    reasons = []
    if path.parts[0] in PRIVATE_ROOTS:
        reasons.append("private_directory")
    if path.suffix.lower() in MEDIA:
        reasons.append("media_or_personal_database")
    if path.suffix.lower() in {".key", ".pem", ".p12", ".pfx"} or (path.name.startswith(".env") and path.name != ".env.example"):
        reasons.append("credential_file")
    if b"\0" in data:
        reasons.append("binary_content")
    for reason, pattern in SECRETS:
        if pattern.search(data):
            reasons.append(reason)
    return reasons


def git(*args, input=None):
    return subprocess.check_output(["git", *args], cwd=ROOT, input=input)


def audit():
    candidates = git("ls-files", "--cached", "--others", "--exclude-standard", "-z").split(b"\0")
    reasons, count = Counter(), 0
    for name in set(candidates) - {b""}:
        relative = name.decode("utf-8", errors="surrogateescape")
        path = ROOT / relative
        count += 1
        if path.is_symlink():
            reasons["symlink_candidate"] += 1
        elif not path.is_file():
            reasons["unreadable_or_nonregular_candidate"] += 1
        elif path.stat().st_size > 2 * 1024 * 1024:
            reasons["oversized_candidate_requires_review"] += 1
        else:
            try:
                reasons.update(classify(relative, path.read_bytes()))
            except OSError:
                reasons["unreadable_or_nonregular_candidate"] += 1
    tracked_ignored = len([p for p in git("ls-files", "-ci", "--exclude-standard", "-z").split(b"\0") if p])
    probes = ["backups/privacy-probe", "local/privacy-probe", "artifacts/privacy-probe", ".env", "personal.m4b"]
    ignored = git("check-ignore", "--stdin", "-z", input=b"\0".join(p.encode() for p in probes) + b"\0").split(b"\0")
    protection_ok = all(p.encode() in ignored for p in probes)
    return {"candidate_files_checked": count, "issue_counts": dict(reasons),
            "tracked_ignored_files": tracked_ignored, "required_ignore_rules_effective": protection_ok,
            "passed": not reasons and not tracked_ignored and protection_ok,
            "scope": "Common secret/serial patterns, private directories and media; not proof that every possible secret is absent",
            "output_policy": "Aggregate counts only; no matched content, identifiers or personal filenames"}


if __name__ == "__main__":
    report = audit()
    destination = ROOT / "artifacts/privacy-audit.json"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    raise SystemExit(0 if report["passed"] else 1)
