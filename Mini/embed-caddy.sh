#!/bin/bash
# Xcode build phase: puts Caddy into the app (Contents/Helpers/caddy) and signs it so it runs inside the app's sandbox.
set -euo pipefail
src="$SRCROOT/Vendor/caddy"
[ -x "$src" ] || { echo "error: Vendor/caddy is missing; run scripts/fetch-caddy.sh" >&2; exit 1; }
dest="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers"
mkdir -p "$dest"
install -m 755 "$src" "$dest/caddy"
identity="${EXPANDED_CODE_SIGN_IDENTITY:--}"
# A real identity gets a secure timestamp; ad-hoc signing (local builds) has none.
timestamp="--timestamp=none"
[ "$identity" != "-" ] && timestamp="--timestamp"
codesign --force --sign "$identity" --identifier "$PRODUCT_BUNDLE_IDENTIFIER.caddy" \
  --entitlements "$SRCROOT/Mini/Caddy.entitlements" --options runtime $timestamp "$dest/caddy"
