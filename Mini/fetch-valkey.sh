#!/bin/bash
# Builds Valkey's server from its official source release into Vendor/valkey-server (it has no
# macOS download). Checks the source against the hash Valkey publishes (valkey-io/valkey-hashes),
# then builds it with the compiler that comes with Xcode: no TLS, nothing else linked in.
#
#   Mini/fetch-valkey.sh
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=9.2.2
SHA256=3f9c5968701a17f16497f77396e2d1ea658c65533a455a0584d7d93fb6c072c8
OUT=Vendor/valkey-server
[ -x "$OUT" ] && "$OUT" --version 2>/dev/null | grep -q "v=$VERSION" && { echo "Valkey $VERSION is already built."; exit 0; }
mkdir -p Vendor
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
curl -fsSL -o "$WORK/valkey.tar.gz" "https://github.com/valkey-io/valkey/archive/refs/tags/$VERSION.tar.gz"
echo "$SHA256  $WORK/valkey.tar.gz" | shasum -a 256 -c - >/dev/null || { echo "The Valkey download doesn't match its published hash." >&2; exit 1; }
mkdir "$WORK/src" && tar -xzf "$WORK/valkey.tar.gz" -C "$WORK/src" --strip-components 1
make -C "$WORK/src" -j"$(sysctl -n hw.ncpu)" BUILD_TLS=no USE_SYSTEMD=no MALLOC=libc valkey-server >"$WORK/build.log" 2>&1 \
  || { tail -30 "$WORK/build.log" >&2; exit 1; }
cp "$WORK/src/src/valkey-server" "$OUT"
strip -x "$OUT"
echo "Built Valkey $VERSION: $(du -h "$OUT" | cut -f1)"
