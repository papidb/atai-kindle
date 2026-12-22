#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export UV_CACHE_DIR="$ROOT/local/cache/uv"
mkdir -p "$ROOT/local" "$ROOT/downloads" "$ROOT/local/src" "$ROOT/artifacts" "$ROOT/local/tmp"
export TMPDIR="$ROOT/local/tmp"
if [[ ! -x "$ROOT/.venv/bin/python" ]]; then
    uv venv --python /opt/homebrew/opt/python@3.14/bin/python3.14 "$ROOT/.venv"
fi
uv pip sync --python "$ROOT/.venv/bin/python" "$ROOT/requirements-dev.txt"
PREFIX="$ROOT/local/tools"
export PATH="$PREFIX/bin:$ROOT/.venv/bin:/opt/homebrew/bin:$PATH"
mkdir -p "$PREFIX/bin"
if [[ ! -x "$PREFIX/bin/getopt" ]]; then
    curl --fail --location -H 'Authorization: Bearer QQ==' 'https://ghcr.io/v2/homebrew/core/gnu-getopt/blobs/sha256:442922ec7b2f94f0b0f9e5036f7e17627973f3904116f78b78dffd663ab35c83' -o "$ROOT/downloads/gnu-getopt-bottle.tar.gz"
    echo '442922ec7b2f94f0b0f9e5036f7e17627973f3904116f78b78dffd663ab35c83  '"$ROOT/downloads/gnu-getopt-bottle.tar.gz" | shasum -a 256 -c -
    tar -xzf "$ROOT/downloads/gnu-getopt-bottle.tar.gz" -C "$ROOT/local"
    ln -sf "$ROOT/local/gnu-getopt/2.42.4/bin/getopt" "$PREFIX/bin/getopt"
fi
build() {
    local name="$1" version="$2" directory="$3"
    [[ ! -f "$PREFIX/.${name}-${version}" ]] || return 0
    local suffix="${4:-tar.gz}"
    local archive="$ROOT/downloads/${name}-${version}.$suffix"
    curl --fail --location --retry 3 "https://ftp.gnu.org/gnu/$directory/${name}-${version}.$suffix" -o "$archive"
    tar -xf "$archive" -C "$ROOT/local/src"
    (
        cd "$ROOT/local/src/${name}-${version}"
        ./configure --prefix="$PREFIX"
        /usr/bin/make -j6
        /usr/bin/make install
    )
    touch "$PREFIX/.${name}-${version}"
}
build make 4.4.1 make
build m4 1.4.20 m4
build autoconf 2.72 autoconf
build automake 1.17 automake
build libtool 2.5.4 libtool
build findutils 4.10.0 findutils tar.xz
build coreutils 9.6 coreutils tar.xz
if [[ ! -x "$PREFIX/bin/pkg-config" ]]; then
    curl --fail --location --retry 3 https://distfiles.ariadne.space/pkgconf/pkgconf-2.3.0.tar.xz -o "$ROOT/downloads/pkgconf-2.3.0.tar.xz"
    tar -xf "$ROOT/downloads/pkgconf-2.3.0.tar.xz" -C "$ROOT/local/src"
    (cd "$ROOT/local/src/pkgconf-2.3.0" && ./configure --prefix="$PREFIX" && /usr/bin/make -j6 && /usr/bin/make install)
    ln -s pkgconf "$PREFIX/bin/pkg-config"
fi
