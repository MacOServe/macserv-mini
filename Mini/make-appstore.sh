#!/bin/bash
# Makes the signed .pkg for App Store Connect. Not yet run end to end: it needs, once, in the Apple
# Developer account, an App ID for com.macserv.mini, an "Apple Distribution" and a "Mac Installer
# Distribution" certificate in the keychain, and a Mac App Store provisioning profile (installed by
# double-clicking it). See PLAN.md › Publishing.
#
#   TEAM=ABCDE12345 PROFILE="MacServe Mini App Store" Mini/make-appstore.sh
#
# Then upload build/appstore/*.pkg with Transporter (or `xcrun altool --upload-app`).
set -euo pipefail
cd "$(dirname "$0")/.."
: "${TEAM:?set TEAM to your 10-character Team ID}"
: "${PROFILE:?set PROFILE to the name of the Mac App Store provisioning profile}"
Mini/fetch-engine.sh
xcodegen generate >/dev/null
rm -rf build/appstore && mkdir -p build/appstore
xcodebuild archive -scheme MacServ -configuration Release -archivePath build/appstore/MacServeMini.xcarchive \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_IDENTITY="Apple Distribution" \
  PROVISIONING_PROFILE_SPECIFIER="$PROFILE" CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO ARCHS=arm64
cat > build/appstore/export.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>installerSigningCertificate</key><string>3rd Party Mac Developer Installer</string>
  <key>provisioningProfiles</key><dict><key>com.macserv.mini</key><string>$PROFILE</string></dict>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath build/appstore/MacServeMini.xcarchive \
  -exportOptionsPlist build/appstore/export.plist -exportPath build/appstore
echo "Made $(ls build/appstore/*.pkg). Check it with: xcrun altool --validate-app -f build/appstore/*.pkg -t macos"
