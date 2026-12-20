#!/bin/bash
# Builds build/Voice Send.app. Usage: bash build.sh [signing-identity-sha1]
# Without an identity the app is ad-hoc signed, which makes macOS forget the
# granted permissions after every rebuild. Run make-signing-cert.sh once and pass
# the printed SHA-1 to keep the permissions stable.
set -euo pipefail
cd "$(dirname "$0")"
A="build/Voice Send.app"
rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cat >"$A/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.voicesend.app</string>
<key>CFBundleName</key><string>Voice Send</string>
<key>CFBundleVersion</key><string>1</string><key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleExecutable</key><string>VoiceSend</string>
<key>CFBundleIconFile</key><string>VoiceSend</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
bash tests/compile.sh src/VoiceSend.m -o "$A/Contents/MacOS/VoiceSend"
I=$(mktemp -d)/i.iconset; mkdir -p "$I"
for s in 16 32 128 256 512; do
 sips -z $s $s docs/logo.png --out "$I/icon_${s}x${s}.png" >/dev/null
 sips -z $((s*2)) $((s*2)) docs/logo.png --out "$I/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$I" -o "$A/Contents/Resources/VoiceSend.icns"
cp THIRD_PARTY_LICENSE_WeChat-MCP.txt "$A/Contents/Resources/"
xattr -cr "$A"
codesign --force --sign "${1:--}" "$A"
echo "Built: $A"
