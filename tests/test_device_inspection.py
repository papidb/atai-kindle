import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("device_inspection", ROOT / "scripts/device_inspection.py")
inspection = importlib.util.module_from_spec(spec)
spec.loader.exec_module(inspection)


def test_runtime_absence_is_not_a_root_filesystem_claim(tmp_path):
    (tmp_path / "system").mkdir()
    (tmp_path / "documents").mkdir()
    (tmp_path / "system/version.txt").write_text("Kindle 5.3.7.3 (private metadata omitted)")
    (tmp_path / "documents/private title.azw").write_bytes(b"personal")
    before = inspection.snapshot(tmp_path)
    report = inspection.inspect_device(tmp_path)
    assert report["firmware"] == "5.3.7.3"
    assert report["runtime_status"] == "not_established"
    assert "private title" not in json.dumps(report)
    assert inspection.compare(before, inspection.snapshot(tmp_path))["complete_match"]


def test_application_presence_does_not_claim_executable_support(tmp_path):
    (tmp_path / "koreader").mkdir()
    (tmp_path / "koreader/reader.lua").write_text("test fixture")
    report = inspection.inspect_device(tmp_path)
    assert report["runtime_status"] == "application_files_present_execution_unverified"


def test_comparison_detects_content_changes_without_names_or_hashes(tmp_path):
    (tmp_path / "private title.azw").write_bytes(b"first")
    before = inspection.snapshot(tmp_path)
    (tmp_path / "private title.azw").write_bytes(b"other")
    after = inspection.snapshot(tmp_path)
    result = inspection.compare(before, after)
    assert result["changed_files"] == 1 and not result["complete_match"]
    assert "private title" not in json.dumps(result)
    assert "sha256" not in json.dumps(result)


def test_symlinks_are_not_followed(tmp_path):
    source, tree = tmp_path / "outside", tmp_path / "tree"
    source.mkdir()
    tree.mkdir()
    (source / "personal.txt").write_text("must not be read")
    (tree / "link").symlink_to(source, target_is_directory=True)
    report = inspection.snapshot(tree)
    assert report["files"] == {} and len(report["symlinks"]) == 1


def test_reports_cannot_be_written_to_device_or_backup(tmp_path):
    import pytest
    with pytest.raises(ValueError, match="artifacts"):
        inspection.write_report({}, tmp_path / "report.json")


def test_comparison_with_read_errors_is_never_a_complete_match():
    failed = {"files": {}, "symlinks": {}, "read_errors": 1, "bytes": 0}
    assert not inspection.compare(failed, failed)["complete_match"]
