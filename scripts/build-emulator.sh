#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/env.sh
source "$(dirname "$0")/env.sh"
uv run --no-project --python "$ROOT/.venv/bin/python" "$ROOT/scripts/prepare-source.py"
cd "$ROOT/vendor/koreader"
./kodev build
