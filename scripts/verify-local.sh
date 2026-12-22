#!/usr/bin/env bash
# Re-run the independent Mac laboratory. Never accesses the Kindle volume.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
public=()
if [[ $# -gt 0 ]]; then
    [[ $# -eq 1 && "$1" == --public ]] || { echo 'Usage: bash scripts/verify-local.sh [--public]' >&2; exit 2; }
    public=(--public)
fi
# shellcheck source=scripts/env.sh
source "$ROOT/scripts/env.sh"
mkdir -p artifacts
uv run --no-project --python "$ROOT/.venv/bin/python" -m pytest tests -q --junitxml=artifacts/python-tests.xml
uv run --no-project --python "$ROOT/.venv/bin/python" scripts/test-emulator.py "${public[@]}"
uv run --no-project --python "$ROOT/.venv/bin/python" scripts/check-screenshots.py
uv run --no-project --python "$ROOT/.venv/bin/python" scripts/audio-lab.py > artifacts/audio-lab.json
uv run --no-project --python "$ROOT/.venv/bin/python" scripts/privacy_audit.py
uv run --no-project --python "$ROOT/.venv/bin/python" -m compileall -q scripts tests
for file in audio/touch-audio.koplugin/*.lua; do
    /opt/homebrew/bin/luajit -b "$file" local/audio-check.luac
done
shellcheck -x scripts/*.sh
git diff --check
echo 'All local checks passed. No device inspection or deployment was performed by this command.'
