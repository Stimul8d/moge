#!/bin/bash
# Builds dist/Moge.app. Pass --install to copy it to ~/Applications and open it.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
app=dist/Moge.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Moge "$app/Contents/MacOS/Moge"
cp Resources/emoji.json Resources/emoji-data-LICENSE "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.sofakaiju.moge</string>
<key>CFBundleName</key><string>Moge</string>
<key>CFBundleExecutable</key><string>Moge</string>
<key>CFBundleIconFile</key><string>Moge</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
art=$(mktemp -d)
trap 'rm -rf "$art"' EXIT
"$app/Contents/MacOS/Moge" --snapshot "$art"
mkdir "$art/Moge.iconset"
for s in 16 32 128 256 512; do
  sips -z $s $s "$art/icon.png" --out "$art/Moge.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$art/icon.png" --out "$art/Moge.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$art/Moge.iconset" -o "$app/Contents/Resources/Moge.icns"
# A fixed identity keeps the Accessibility permission after a rebuild. An ad hoc one ("-") loses it.
identity="${MOGE_SIGN_IDENTITY:-Huntley Local Dev}"
security find-identity -v -p codesigning | grep -q "\"$identity\"" || identity="-"
codesign --force --sign "$identity" "$app"
if [ "${1:-}" = "--install" ]; then
  mkdir -p ~/Applications
  pkill -x Moge || true
  rm -rf ~/Applications/Moge.app
  cp -R "$app" ~/Applications/
  open ~/Applications/Moge.app
fi
echo "Built $app"
