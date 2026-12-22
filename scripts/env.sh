#!/usr/bin/env bash
# Source this file from project scripts, not directly from an interactive shell.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export PATH="$ROOT/local/tools/bin:$ROOT/.venv/bin:/opt/homebrew/bin:$PATH"
export UV_CACHE_DIR="$ROOT/local/cache/uv"
export TMPDIR="$ROOT/local/tmp"
export USE_NO_CCACHE=1
export PARALLEL_JOBS=6
export MACOSX_DEPLOYMENT_TARGET=14.0
export KO_DONT_CONFIRM_EXIT=1
# Upstream expects Homebrew-style GNU utility names on macOS.
for tool in ln readlink realpath install cp; do
    if [[ -x "$ROOT/local/tools/bin/$tool" ]]; then
        /bin/ln -sf "$tool" "$ROOT/local/tools/bin/g$tool"
    fi
done
/bin/ln -sf "$ROOT/scripts/wget-compat.py" "$ROOT/local/tools/bin/wget"
if [[ ! -x "$ROOT/local/tools/bin/flock" ]]; then
    /usr/bin/clang -O2 -Wall -Wextra "$ROOT/scripts/flock-fd.c" -o "$ROOT/local/tools/bin/flock"
fi
