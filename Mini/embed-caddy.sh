#!/bin/bash
# Xcode build phase: puts the web server into the app (Contents/Helpers/caddy) and signs it so it runs inside the app's
# sandbox. FrankenPHP (Caddy with PHP) by default; MINI_ENGINE=caddy for plain Caddy. Contents/Helpers/engine.txt
# says which, so the app only offers PHP when it's there.
set -euo pipefail
engine="${MINI_ENGINE:-frankenphp}"
src="$SRCROOT/Vendor/$engine"
[ -x "$src" ] || { echo "error: Vendor/$engine is missing; run Mini/fetch-engine.sh" >&2; exit 1; }
dest="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers"
mkdir -p "$dest"
install -m 755 "$src" "$dest/caddy"
mkdir -p "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
echo "$engine" > "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/engine.txt"
identity="${EXPANDED_CODE_SIGN_IDENTITY:--}"
# A real identity gets a secure timestamp; ad-hoc signing (local builds) has none.
timestamp="--timestamp=none"
[ "$identity" != "-" ] && timestamp="--timestamp"
codesign --force --sign "$identity" --identifier "$PRODUCT_BUNDLE_IDENTIFIER.caddy" \
  --entitlements "$SRCROOT/Mini/Caddy.entitlements" --options runtime $timestamp "$dest/caddy"

# Valkey (Mini/fetch-valkey.sh), if it was built: the app offers it only when it's in here.
if [ -x "$SRCROOT/Vendor/valkey-server" ]; then
  install -m 755 "$SRCROOT/Vendor/valkey-server" "$dest/valkey-server"
  codesign --force --sign "$identity" --identifier "$PRODUCT_BUNDLE_IDENTIFIER.valkey" \
    --entitlements "$SRCROOT/Mini/Caddy.entitlements" --options runtime $timestamp "$dest/valkey-server"
else
  rm -f "$dest/valkey-server"
fi

# PostgreSQL (Mini/fetch-postgres.sh), if it was built: a folder (bin, lib, share) in Resources, every program in it signed
# to run inside the sandbox. The app offers PostgreSQL only when it's in here.
rm -rf "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/postgres"
if [ -x "$SRCROOT/Vendor/postgres/bin/postgres" ]; then
  pg="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/postgres"
  cp -R "$SRCROOT/Vendor/postgres" "$pg"
  # Programs and libraries signed by one real identity trust each other; ad-hoc signed ones (local builds) need library validation off.
  pg_entitlements="$SRCROOT/Mini/Caddy.entitlements"
  [ "$identity" = "-" ] && pg_entitlements="$SRCROOT/Mini/Postgres-adhoc.entitlements"
  find "$pg" -type f \( -perm -u+x -o -name '*.dylib' -o -name '*.so' \) | while read -r file; do
    if file "$file" | grep -q "Mach-O"; then
      codesign --force --sign "$identity" --identifier "$PRODUCT_BUNDLE_IDENTIFIER.postgres.$(basename "$file")" \
        --entitlements "$pg_entitlements" --options runtime $timestamp "$file"
    fi
  done
fi
