#!/bin/bash
# Regression tests using a simulated hdiutil inventory; no disk is mounted.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/dmg-mount.sh
state=$(mktemp -d)
trap 'rm -rf "$state"' EXIT
export TEST_IMAGE="$state/Soundlane.dmg"
python3 -c '
import os, plistlib, sys
images = [{"image-path": "/unrelated.dmg", "system-entities": [{"dev-entry": "/dev/disk9"}]}]
if sys.argv[1] == "attached":
    images.append({"image-path": os.environ["TEST_IMAGE"], "system-entities": [{"dev-entry": "/dev/disk5"}, {"dev-entry": "/dev/disk5s1", "mount-point": "/Volumes/Soundlane"}]})
plistlib.dump({"images": images}, sys.stdout.buffer)
' attached > "$state/attached.plist"
python3 -c '
import os, plistlib, sys
images = [{"image-path": "/unrelated.dmg", "system-entities": [{"dev-entry": "/dev/disk9"}]}]
if sys.argv[1] == "attached":
    images.append({"image-path": os.environ["TEST_IMAGE"], "system-entities": [{"dev-entry": "/dev/disk5"}, {"dev-entry": "/dev/disk5s1", "mount-point": "/Volumes/Soundlane"}]})
plistlib.dump({"images": images}, sys.stdout.buffer)
' detached > "$state/detached.plist"
# Tests are intentionally fast and never invoke real sync/sleep/hdiutil.
sync() { :; }
sleep() { :; }
hdiutil() {
  case "$1" in
    info)
      [[ "$mode" != inventory_error ]] || return 1
      cat "$state/$(cat "$state/attachment").plist"
      ;;
    detach)
      [[ "${*: -1}" == /dev/disk5 ]] || { echo "Wrong device" >&2; return 99; }
      echo "$*" >> "$state/calls"
      case "$mode" in
        normal) echo detached > "$state/attachment" ;;
        busy_then_gone) echo detached > "$state/attachment"; return 1 ;;
        force) if [[ "$2" == -force ]]; then echo detached > "$state/attachment"; else return 1; fi ;;
        stuck) return 1 ;;
      esac
      ;;
    *) return 99 ;;
  esac
}
run_case() {
  mode="$1"
  echo "$2" > "$state/attachment"
  : > "$state/calls"
  if [[ "$3" == success ]]; then
    detach_image "$TEST_IMAGE"
    [[ "$(cat "$state/attachment")" == detached ]]
  else
    if detach_image "$TEST_IMAGE"; then echo "Unexpected success: $mode" >&2; exit 1; fi
  fi
  [[ "$(wc -l < "$state/calls" | tr -d ' ')" == "$4" ]]
  printf 'PASS: %s (%s)\n' "$mode" "$2"
}
run_case normal attached success 1
run_case busy_then_gone attached success 1
run_case normal detached success 0
run_case force attached success 6
run_case stuck attached failure 6
run_case inventory_error attached failure 0
