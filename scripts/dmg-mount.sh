#!/bin/bash
# Source from build.sh. Identify the image, not a potentially stale mount path.
image_device() {
  hdiutil info -plist | python3 -c '
import os, plistlib, re, sys
wanted = os.path.realpath(sys.argv[1])
data = plistlib.loads(sys.stdin.buffer.read())
if not isinstance(data.get("images"), list):
    raise ValueError("Invalid hdiutil attachment inventory")
matches = [i for i in data["images"] if i.get("image-path") and os.path.realpath(i["image-path"]) == wanted]
if not matches:
    sys.exit(0)
if len(matches) != 1:
    raise ValueError("Image has multiple attachments")
devices = [e.get("dev-entry", "") for e in matches[0].get("system-entities", [])]
whole = [d for d in devices if re.fullmatch(r"/dev/disk[0-9]+", d)]
if len(set(whole)) == 1:
    print(whole[0])
else:
    partitions = [d for d in devices if re.fullmatch(r"/dev/disk[0-9]+(?:s[0-9]+)+", d)]
    if len(partitions) != 1:
        raise ValueError("Cannot identify attached image device")
    print(partitions[0])
' "$1"
}

detach_image() {
  local image="$1" device attempt
  for attempt in 1 2 3 4 5; do
    device=$(image_device "$image") || return 1
    # An earlier eject may finish asynchronously despite reporting Resource busy.
    [[ -n "$device" ]] || return 0
    sync
    hdiutil detach "$device" || true
    device=$(image_device "$image") || return 1
    [[ -n "$device" ]] || return 0
    sleep 2
  done
  # Use force only for our own still-attached image after normal retries.
  device=$(image_device "$image") || return 1
  [[ -n "$device" ]] || return 0
  sync
  hdiutil detach -force "$device" || true
  for attempt in 1 2 3 4 5; do
    device=$(image_device "$image") || return 1
    [[ -n "$device" ]] || return 0
    sleep 2
  done
  echo "Could not detach image: $image ($device)" >&2
  return 1
}
