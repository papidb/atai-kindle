#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p artifacts local/tmp
export TMPDIR="$ROOT/local/tmp"
export UV_CACHE_DIR="$ROOT/local/cache/uv"
bash scripts/bootstrap-tools.sh
if [[ ! -d vendor/koreader/.git ]]; then
    git clone --depth 1 --branch v2026.07.1 https://github.com/koreader/koreader.git vendor/koreader
fi
[[ "$(git -C vendor/koreader rev-parse HEAD)" == 9192014d8bd82a91dc1012473be0f238dedfdb54 ]] || {
    echo 'Unexpected upstream commit; refusing to overwrite existing source.' >&2
    exit 1
}
git -C vendor/koreader submodule update --init --recursive --depth 1 --jobs 6
bash scripts/build-emulator.sh
uv run --no-project --python .venv/bin/python scripts/fixtures.py
uv run --no-project --python .venv/bin/python scripts/configure-profile.py
