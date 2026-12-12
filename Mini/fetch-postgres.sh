#!/bin/bash
# Builds PostgreSQL from its official source release into Vendor/postgres/ (bin, lib, share), a folder
# that works wherever it's put (the app keeps it in Contents/Resources/postgres). Checks the source
# against the hash postgresql.org publishes. No ICU, readline, SSL or other libraries are needed.
#
#   Mini/fetch-postgres.sh
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=18.7
SHA256=441dfae4280cae3e0425e5f876f80559fb0731c140f1aae22b3e5a54d0411bfd
OUT="$PWD/Vendor/postgres"
[ -x "$OUT/bin/postgres" ] && "$OUT/bin/postgres" --version | grep -q " $VERSION" && { echo "PostgreSQL $VERSION is already built."; exit 0; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
curl -fsSL -o "$WORK/pg.tar.bz2" "https://ftp.postgresql.org/pub/source/v$VERSION/postgresql-$VERSION.tar.bz2"
echo "$SHA256  $WORK/pg.tar.bz2" | shasum -a 256 -c - >/dev/null || { echo "The PostgreSQL download doesn't match its published hash." >&2; exit 1; }
mkdir "$WORK/src" && tar -xjf "$WORK/pg.tar.bz2" -C "$WORK/src" --strip-components 1
cd "$WORK/src"
./configure --prefix="$WORK/install" --without-icu --without-readline --without-zlib --without-openssl --disable-nls >"$WORK/build.log" 2>&1 \
  && make -j"$(sysctl -n hw.ncpu)" >>"$WORK/build.log" 2>&1 \
  && make install >>"$WORK/build.log" 2>&1 \
  || { tail -30 "$WORK/build.log" >&2; exit 1; }
rm -rf "$OUT" && mkdir -p "$OUT/bin"
# What a server needs: the server, initdb, pg_ctl-free start (the app runs postgres itself), psql for people, and its data files.
for tool in postgres initdb; do cp "$WORK/install/bin/$tool" "$OUT/bin/"; done
cp -R "$WORK/install/share" "$OUT/share"
cp -R "$WORK/install/lib" "$OUT/lib" 2>/dev/null || mkdir -p "$OUT/lib"
rm -rf "$OUT/share/doc" "$OUT/share/man" "$OUT/lib/pkgconfig"
find "$OUT/lib" -name "*.a" -delete
# Only the client library is wanted (initdb and the standby module use it), found beside them rather than where it was built.
rm -f "$OUT"/lib/libecpg* "$OUT"/lib/libpgtypes*
install_name_tool -id "@loader_path/libpq.5.dylib" "$OUT/lib/libpq.5.dylib"
install_name_tool -change "$WORK/install/lib/libpq.5.dylib" "@executable_path/../lib/libpq.5.dylib" "$OUT/bin/initdb"
install_name_tool -change "$WORK/install/lib/libpq.5.dylib" "@loader_path/../libpq.5.dylib" "$OUT/lib/postgresql/libpqwalreceiver.dylib"
if otool -L "$OUT"/bin/* "$OUT"/lib/*.dylib "$OUT"/lib/postgresql/*.dylib | grep -q "$WORK"; then echo "A program still points at the build folder." >&2; exit 1; fi
strip -x "$OUT/bin/"* 2>/dev/null || true
echo "Built PostgreSQL $VERSION: $(du -sh "$OUT" | cut -f1)"
