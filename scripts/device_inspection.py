"""Read-only USB inspection. Reports contain no personal filenames or identifiers."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import stat

ROOT = Path(__file__).resolve().parents[1]
APPLICATION_PATHS = (
    "koreader", "koreader/koreader.sh", "koreader/reader.lua",
    "extensions", "extensions/koreader", "extensions/MRInstaller",
    "mrpackages", "mkk", "usbnet",
)
LAUNCHERS = ("KUAL-KDK-1.0.azw2", "KUAL-KDK-2.0.azw2", "KUAL.azw2")


def inspect_device(device):
    if not device.is_dir():
        raise ValueError("Device volume is unavailable")
    paths = {name: (device / name).exists() for name in APPLICATION_PATHS}
    launchers = {name: (device / "documents" / name).is_file() for name in LAUNCHERS}
    result = {"firmware": None, "application_paths": paths, "launcher_files": launchers,
              "runtime_status": "not_established", "changes_requested": False,
              "scope": "USB-visible files only; root filesystem and app execution not inspected"}
    try:
        with (device / "system/version.txt").open("r", errors="replace") as stream:
            match = re.search(r"\b5\.\d+(?:\.\d+)*\b", stream.read(4096))
            result["firmware"] = match.group(0) if match else None
    except OSError:
        result["version_read_error"] = True
    docs = device / "documents"
    try:
        result["launcher_name_matches"] = sum(
            1 for entry in docs.iterdir() if entry.is_file()
            and re.search(r"(?i)(kual|koreader|kindlelauncher)", entry.name))
    except OSError:
        result["launcher_name_matches"] = None
    if any(paths.values()) or any(launchers.values()) or result["launcher_name_matches"]:
        # Installed files alone do not prove launchability or a working prerequisite.
        result["runtime_status"] = "application_files_present_execution_unverified"
    return result


def snapshot(directory):
    """Hash regular files without following symlinks; return an in-memory index only."""
    files, symlinks, errors, total_bytes = {}, {}, 0, 0

    def on_error(_):
        nonlocal errors
        errors += 1

    for parent, directories, names in os.walk(directory, followlinks=False, onerror=on_error):
        for name in directories[:]:
            path = Path(parent) / name
            if path.is_symlink():
                directories.remove(name)
                try:
                    symlinks[str(path.relative_to(directory))] = os.readlink(path)
                except OSError:
                    errors += 1
        for name in names:
            path = Path(parent) / name
            try:
                if path.is_symlink():
                    symlinks[str(path.relative_to(directory))] = os.readlink(path)
                    continue
                fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
                with os.fdopen(fd, "rb") as stream:
                    before = os.fstat(stream.fileno())
                    if not stat.S_ISREG(before.st_mode):
                        errors += 1
                        continue
                    digest = hashlib.file_digest(stream, "sha256").hexdigest()
                    after = os.fstat(stream.fileno())
                if (before.st_size, before.st_mtime_ns) != (after.st_size, after.st_mtime_ns):
                    errors += 1
                    continue
                files[str(path.relative_to(directory))] = (after.st_size, digest)
                total_bytes += after.st_size
            except OSError:
                errors += 1
    return {"files": files, "symlinks": symlinks, "read_errors": errors, "bytes": total_bytes}


def compare(first, second):
    """Only aggregate counts leave this function; never emit book names or hashes."""
    a, b = first["files"], second["files"]
    errors = first["read_errors"] + second["read_errors"]
    changed = sum(a[name] != b[name] for name in a.keys() & b.keys())
    categories = {}
    for name in a.keys() & b.keys():
        if a[name] == b[name]:
            continue
        if name.startswith((".Spotlight-V100/", ".fseventsd/", ".Trashes/", "._")) or name.endswith(".DS_Store"):
            category = "host_volume_metadata"
        elif name.startswith("system/"):
            category = "device_system_files"
        elif name.startswith(("documents/", "music/", "audible/", "pictures/")):
            category = "personal_content_or_reading_state"
        else:
            category = "other"
        categories[category] = categories.get(category, 0) + 1
    missing, added = len(a.keys() - b.keys()), len(b.keys() - a.keys())
    links_match = first["symlinks"] == second["symlinks"]
    return {"first_file_count": len(a), "second_file_count": len(b),
            "first_bytes": first["bytes"], "second_bytes": second["bytes"],
            "changed_files": changed, "changed_file_categories": categories,
            "first_only_files": missing, "second_only_files": added,
            "symlinks_match": links_match, "read_errors": errors,
            "complete_match": not (errors or changed or missing or added) and links_match}


def write_report(report, destination):
    destination = destination.resolve()
    if not destination.is_relative_to((ROOT / "artifacts").resolve()):
        raise ValueError("Reports must stay inside the project's ignored artifacts directory")
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text(json.dumps(report, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", type=Path, default=Path("/Volumes/Kindle"))
    parser.add_argument("--backup", type=Path)
    parser.add_argument("--report", type=Path, default=ROOT / "artifacts/device-inspection.json")
    args = parser.parse_args()
    # Validate the output location before reading anything or creating files.
    if not args.report.resolve().is_relative_to((ROOT / "artifacts").resolve()):
        parser.error("Report destination must be inside artifacts/")
    if args.backup and not args.backup.resolve().is_relative_to((ROOT / "backups").resolve()):
        parser.error("Backup must remain inside the project's backups directory")
    report = inspect_device(args.device)
    before = snapshot(args.device)
    if args.backup:
        if not args.backup.is_dir():
            parser.error("Backup directory is unavailable")
        backup_before = snapshot(args.backup)
        report["backup_comparison"] = compare(before, backup_before)
    report["device_before_after"] = compare(before, snapshot(args.device))
    if args.backup:
        report["backup_before_after"] = compare(backup_before, snapshot(args.backup))
    write_report(report, args.report)
    print(json.dumps(report, indent=2))
    stable = report["device_before_after"]["complete_match"] and report.get("backup_before_after", {"complete_match": True})["complete_match"]
    return 0 if stable else 1


if __name__ == "__main__":
    raise SystemExit(main())
