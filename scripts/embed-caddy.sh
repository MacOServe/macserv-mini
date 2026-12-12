#!/bin/bash
# Xcode build phase: puts Caddy into the app (Contents/Helpers/caddy) and signs it so it runs inside the app's sandbox.
set -euo pipefail
src="$SRCROOT/Vendor/caddy"
[ -x "$src" ] || { echo "error: Vendor/caddy is missing; run scripts/fetch-caddy.sh" >&2; exit 1; }
dest="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers"
mkdir -p "$dest"
install -m 755 "$src" "$dest/caddy"
codesign --force --sign "${EXPANDED_CODE_SIGN_IDENTITY:--}" --identifier "$PRODUCT_BUNDLE_IDENTIFIER.caddy" \
  --entitlements "$SRCROOT/Config/Caddy.entitlements" --options runtime --timestamp=none "$dest/caddy"
