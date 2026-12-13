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
cp Resources/BrandMark.png "$app/Contents/Resources/BrandMark.png"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
# Stage a writable image, apply Finder styling, then compress it. No extra packages.
mkdir -p "$work/dmg/.background"
ditto "$app" "$work/dmg/Soundlane.app"
ln -s /Applications "$work/dmg/Applications"
cp Resources/DMGBackground.png "$work/dmg/.background/background.png"
# Finder needs a mounted, writable volume to persist .DS_Store and its alias.
rw="$work/Soundlane-rw.dmg"
mount="/Volumes/Soundlane"
if [[ -e "$mount" ]]; then
  echo "Refusing to overwrite an existing mounted Soundlane volume" >&2
  exit 1
fi
mounted=0
cleanup() {
  if [[ "$mounted" == 1 ]]; then hdiutil detach "$mount" || hdiutil detach -force "$mount" || true; fi
}
trap cleanup EXIT
size_kb=$(( $(du -sk "$work/dmg" | cut -f1) + 32768 ))
hdiutil create -size "${size_kb}k" -volname Soundlane -fs HFS+ -srcfolder "$work/dmg" -format UDRW -ov "$rw"
hdiutil attach "$rw" -readwrite -noverify -noautoopen
mounted=1
# Retry transient Finder startup failures; never silently publish a plain DMG.
styled=0
for attempt in 1 2 3; do
  if /usr/bin/osascript scripts/style-dmg.applescript Soundlane; then
    sync
    for wait in 1 2 3 4 5; do
      if [[ -s "$mount/.DS_Store" ]]; then styled=1; break; fi
      sleep 2
    done
    [[ "$styled" == 1 ]] && break
  fi
  echo "Finder layout attempt $attempt failed; retrying" >&2
  sleep 3
done
if [[ "$styled" != 1 ]]; then
  echo "Installer styling failed: Finder did not save the custom layout" >&2
  exit 1
fi
sync
for attempt in 1 2 3 4 5; do
  if hdiutil detach "$mount"; then mounted=0; break; fi
  sleep 2
done
[[ "$mounted" == 0 ]] || { echo "Could not detach writable image" >&2; exit 1; }
hdiutil convert "$rw" -format UDZO -imagekey zlib-level=9 -ov -o "$out/Soundlane-Universal.dmg"
hdiutil verify "$out/Soundlane-Universal.dmg"
# Check the shipped image, not merely the staging directory.
hdiutil attach "$out/Soundlane-Universal.dmg" -readonly -noautoopen
mounted=1
test -s "$mount/.DS_Store"
test -s "$mount/.background/background.png"
test "$(readlink "$mount/Applications")" = /Applications
codesign --verify --strict --verbose=2 "$mount/Soundlane.app"
lipo "$mount/Soundlane.app/Contents/MacOS/Soundlane" -verify_arch arm64 x86_64
hdiutil detach "$mount"
mounted=0
(cd "$out" && shasum -a 256 Soundlane-Universal.dmg > SHA256SUMS.txt)
