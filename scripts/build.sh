#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=14.0
out="$PWD/dist"
work="$PWD/.build/packaging"
rm -rf "$out" "$work"
mkdir -p "$out" "$work"
for arch in arm64 x86_64; do
  swift build -c release --arch "$arch" --scratch-path "$PWD/.build/$arch" --product Soundlane
  bin="$(swift build -c release --arch "$arch" --scratch-path "$PWD/.build/$arch" --show-bin-path)"
  cp "$bin/Soundlane" "$work/Soundlane-$arch"
done
app="$out/Soundlane.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/AppIcon.iconset"
lipo -create "$work/Soundlane-arm64" "$work/Soundlane-x86_64" -output "$app/Contents/MacOS/Soundlane"
lipo "$app/Contents/MacOS/Soundlane" -verify_arch arm64 x86_64
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" Resources/AppIcon.png --out "$work/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size*2))
  sips -z "$double" "$double" Resources/AppIcon.png --out "$work/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
mkdir -p "$work/dmg"
ditto "$app" "$work/dmg/Soundlane.app"
ln -s /Applications "$work/dmg/Applications"
hdiutil create -volname Soundlane -srcfolder "$work/dmg" -format UDZO -ov "$out/Soundlane-Universal.dmg"
hdiutil verify "$out/Soundlane-Universal.dmg"
(cd "$out" && shasum -a 256 Soundlane-Universal.dmg > SHA256SUMS.txt)
