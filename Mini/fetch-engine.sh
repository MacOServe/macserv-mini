#!/bin/bash
# Downloads the pinned web server into Vendor/, checking it against a pinned checksum, for Mini/embed-caddy.sh to put in the app.
#
#   Mini/fetch-engine.sh                        FrankenPHP: Caddy with PHP built in (about 210 MB)
#   MINI_ENGINE=caddy Mini/fetch-engine.sh      plain Caddy, no PHP (about 40 MB)
#
# To update, change the version and its checksum here: FrankenPHP's is the "digest" GitHub shows for the release file
# (gh release view vX --repo php/frankenphp --json assets); Caddy's is in its caddy_X_checksums.txt (SHA-512).
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Vendor
engine="${MINI_ENGINE:-frankenphp}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

case "$engine" in
frankenphp)
  version="1.14.1"
  sha256="bb28f237412b4dd7ae2f6a7ffd52dbb1db3da9623a00165d40a2f89f403fbd47"
  if [ -x Vendor/frankenphp ] && [ "$(shasum -a 256 Vendor/frankenphp | awk '{print $1}')" = "$sha256" ]; then
    echo "FrankenPHP v$version already in Vendor/"; exit 0
  fi
  curl -fsSL -o "$tmp/frankenphp" "https://github.com/php/frankenphp/releases/download/v$version/frankenphp-mac-arm64"
  [ "$(shasum -a 256 "$tmp/frankenphp" | awk '{print $1}')" = "$sha256" ] || { echo "Checksum mismatch for FrankenPHP" >&2; exit 1; }
  install -m 755 "$tmp/frankenphp" Vendor/frankenphp
  echo "FrankenPHP v$version is in Vendor/frankenphp"
  ;;
caddy)
  version="2.11.9"
  if [ -x Vendor/caddy ] && [ "$(Vendor/caddy version | awk '{print $1}')" = "v$version" ]; then
    echo "Caddy v$version already in Vendor/"; exit 0
  fi
  base="https://github.com/caddyserver/caddy/releases/download/v$version"
  tarball="caddy_${version}_mac_arm64.tar.gz"
  curl -fsSL -o "$tmp/$tarball" "$base/$tarball"
  curl -fsSL -o "$tmp/checksums.txt" "$base/caddy_${version}_checksums.txt"
  want="$(grep " $tarball\$" "$tmp/checksums.txt" | awk '{print $1}')"
  got="$(shasum -a 512 "$tmp/$tarball" | awk '{print $1}')"
  [ -n "$want" ] && [ "$want" = "$got" ] || { echo "Checksum mismatch for $tarball" >&2; exit 1; }
  tar -xzf "$tmp/$tarball" -C "$tmp" caddy
  install -m 755 "$tmp/caddy" Vendor/caddy
  echo "Caddy v$version is in Vendor/caddy"
  ;;
*) echo "MINI_ENGINE must be frankenphp or caddy" >&2; exit 2 ;;
esac
