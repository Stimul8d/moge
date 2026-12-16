#!/bin/bash
# Builds dist/Moge.app.
#   --install  copies it to ~/Applications and opens it
#   --release  builds for Apple silicon and Intel, and makes dist/Moge.zip
#
# GIF search needs a Klipy key. The key comes from MOGE_KLIPY_KEY, or from the keychain item that Moge saves.
# Never commit the key, because this repo is public.
set -euo pipefail
cd "$(dirname "$0")/.."
klipy_key="${MOGE_KLIPY_KEY:-$(security find-generic-password -s com.sofakaiju.moge -a klipy -w 2>/dev/null || true)}"
if [ "${1:-}" = "--release" ] && [ -z "$klipy_key" ]; then
  echo "No Klipy key, so GIF search would not work in this release." >&2
  exit 1
fi
if [ "${1:-}" = "--release" ]; then
  swift build -c release --arch arm64 --arch x86_64
  bin=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Moge
else
  swift build -c release
  bin=.build/release/Moge
fi
app=dist/Moge.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Moge"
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
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
[ -z "$klipy_key" ] || plutil -insert MogeKlipyKey -string "$klipy_key" "$app/Contents/Info.plist"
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
if [ "${1:-}" = "--release" ]; then
  codesign --verify --deep --strict "$app"
  rm -f dist/Moge.zip
  ditto -c -k --sequesterRsrc --keepParent "$app" dist/Moge.zip
  lipo -archs "$app/Contents/MacOS/Moge"
  du -h dist/Moge.zip
fi
echo "Built $app"
