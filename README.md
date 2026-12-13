# Soundlane

A minimal native local music player for macOS. RootPrompt · `ir.rootprompt.soundlane`.

## Design

![Flat monochrome app icon](Resources/AppIcon.png)

Black interface by default, with optional Light and System appearance, native macOS window controls, collapsible playlist and six accent themes: Ocean (default for new installations), Amethyst, Emerald, Ruby, Amber and Graphite. The icon is flat black and white, with no gradient, shadow or bevel. Album art is displayed in its original colors.

## v1.0.2 design corrections

The main window targets 420 × 390 points (216 points high with the playlist collapsed), with a 112-point album cover, 38-point play/pause button, 34-point playlist rows, and a single 32-point header sharing the native traffic-light row. Existing oversized windows are reset to the compact default at launch; the expanded window can be resized. The six accent themes never tint the window background. Dark (black) is the default, Light uses neutral white, and System follows macOS appearance. The appearance choice is saved independently of the accent. The flat monochrome waveform icon is unchanged.

## Features

- Open individual audio files or entire folders, or drag and drop them into the player.
- Play, pause, seek, skip, shuffle, repeat one/all, volume and favorites.
- Embedded album art, title and artist; track duration, playlist sorting and removal.
- Remember the playlist, last track and playback position; no automatic playback on launch.
- Local audio only, no network or analytics. Uses native AVFoundation decoding; MP3, FLAC, AAC/M4A, WAV, AIFF, ALAC and other formats supported by the OS. Unsupported or damaged files are reported, not silently converted.
- macOS 14 or later, Intel and Apple Silicon; no third-party runtime dependencies.

## Build with GitHub only

1. Create an empty repository named `soundlane` at https://github.com/new (do not initialize with a README).
2. Extract the source ZIP and open Terminal in the `Soundlane` directory. Run:

```sh
git init -b main
git add .
git commit -m "Initial Soundlane release"
git remote add origin https://github.com/sysctrladm/soundlane.git
git push -u origin main
```

If your repository already exists and has commits, clone it first and copy these source files into it instead. GitHub authentication is required to push. No local Xcode, Homebrew, Python, Node or other build dependencies are needed. GitHub Actions uses the macOS 15 hosted image with stable Xcode 16.4, runs tests, builds both CPU architectures, and produces a single DMG. In GitHub, open **Actions → Build Soundlane → successful run → Artifacts → Soundlane-macOS-Universal**. Extract the artifact, open the DMG and drag Soundlane into Applications.

For a permanent GitHub release, tag and push a version:

```sh
git tag v1.0.2
git push origin v1.0.2
```

The workflow publishes a DMG and SHA-256 checksum under Releases. If you change the version, update Resources/Info.plist and the version shown in ThemeSettings first. Workflows can also be started manually in Actions.

## Signing and verification

The installer is ad-hoc signed, not Developer ID signed or notarized. A downloaded copy can be blocked by Gatekeeper. Review the source and verify the SHA-256 checksum before opening. For public distribution, configure Developer ID signing and Apple notarization; do not disable Gatekeeper globally. No Apple developer account or certificates were supplied for this initial build.

## Status

The prior v1.0.1 application compiled on GitHub for Apple Silicon and Intel; its packaging fix is retained. The v1.0.2 portable core tests cover appearance persistence encoding, layout constants, queue, time, themes and folder discovery. The revised macOS-only window and appearance behavior still require a GitHub build and a visual check on macOS. No mockup album art is bundled; real artwork is read from local tracks.

## Source layout

- `Sources/Soundlane/` — SwiftUI, AppKit and AVFoundation player
- `Sources/SoundlaneCore/` — queue logic, themes and time formatting
- `Tests/` — core unit tests
- `Resources/` — flat vector icon, PNG and bundle metadata
- `scripts/build.sh` — universal app assembly and DMG packaging
- `.github/workflows/build.yml` — build, test, artifacts and tagged releases
