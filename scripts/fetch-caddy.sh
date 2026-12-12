#!/bin/bash
# Downloads the pinned Caddy release into Vendor/caddy, checking it against Caddy's published SHA-512 checksums.
# To update: change VERSION, run this, and commit nothing from Vendor/ (it's ignored).
set -euo pipefail
VERSION="2.11.9"
cd "$(dirname "$0")/.."
mkdir -p Vendor
if [ -x Vendor/caddy ] && [ "$(Vendor/caddy version | awk '{print $1}')" = "v$VERSION" ]; then
  echo "Caddy v$VERSION already in Vendor/"; exit 0
fi
base="https://github.com/caddyserver/caddy/releases/download/v$VERSION"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
tarball="caddy_${VERSION}_mac_arm64.tar.gz"
curl -fsSL -o "$tmp/$tarball" "$base/$tarball"
curl -fsSL -o "$tmp/checksums.txt" "$base/caddy_${VERSION}_checksums.txt"
want="$(grep " $tarball\$" "$tmp/checksums.txt" | awk '{print $1}')"
got="$(shasum -a 512 "$tmp/$tarball" | awk '{print $1}')"
[ -n "$want" ] && [ "$want" = "$got" ] || { echo "Checksum mismatch for $tarball" >&2; exit 1; }
tar -xzf "$tmp/$tarball" -C "$tmp" caddy
install -m 755 "$tmp/caddy" Vendor/caddy
echo "Caddy v$VERSION is in Vendor/caddy"
