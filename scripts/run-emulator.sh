#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/env.sh
source "$(dirname "$0")/env.sh"
export KO_HOME="$ROOT/local/profile"
mkdir -p "$KO_HOME" "$ROOT/local/library" "$ROOT/local/inbox"
cd "$ROOT/vendor/koreader"
exec ./kodev run --no-build --screen-width=600 --screen-height=800 --screen-dpi=167 "${1:-$ROOT/local/library}"
