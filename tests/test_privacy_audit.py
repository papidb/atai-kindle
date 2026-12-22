import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("privacy_audit", ROOT / "scripts/privacy_audit.py")
privacy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(privacy)


def test_private_directories_and_media_are_rejected():
    assert "private_directory" in privacy.classify("backups/copy.txt", b"test")
    assert "media_or_personal_database" in privacy.classify("documents/personal.m4b", b"test")


def test_secrets_and_device_identifiers_are_rejected():
    assert "possible_device_serial" in privacy.classify("notes.txt", b"B0" + b"1" * 14)
    assert "cloud_access_key" in privacy.classify("notes.txt", b"AK" + b"IA" + b"X" * 16)
    assert "credential_literal" in privacy.classify("config.py", b'password=' + b'"not-a-real-secret"')
    marker = b"-----BEGIN " + b"PRIVATE KEY-----\n"
    assert "private_key" in privacy.classify("notes.txt", marker)


def test_safe_code_is_accepted():
    assert privacy.classify("scripts/example.py", b'print("local fixture")\n') == []


def test_git_candidates_and_ignore_rules_are_clean():
    report = privacy.audit()
    assert report["passed"], report
