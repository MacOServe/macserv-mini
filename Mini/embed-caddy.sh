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
