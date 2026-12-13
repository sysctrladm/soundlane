# Soundlane

A minimal native local music player for macOS. RootPrompt · `ir.rootprompt.soundlane`.

## Design

![Flat monochrome app icon](Resources/AppIcon.png)

Permanent black interface, white text, native macOS window controls, collapsible playlist and six accent themes: Graphite (default), Ocean, Amethyst, Emerald, Ruby and Amber. The icon is flat black and white, with no gradient, shadow or bevel. Album art is displayed in its original colors.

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
git tag v1.0.0
git push origin v1.0.0
```

The workflow publishes a DMG and SHA-256 checksum under Releases. If you change the version, update Resources/Info.plist and the version shown in ThemeSettings first. Workflows can also be started manually in Actions.

## Signing and verification

The installer is ad-hoc signed, not Developer ID signed or notarized. A downloaded copy can be blocked by Gatekeeper. Review the source and verify the SHA-256 checksum before opening. For public distribution, configure Developer ID signing and Apple notarization; do not disable Gatekeeper globally. No Apple developer account or certificates were supplied for this initial build.

## Status

The portable Swift tests have been run in Linux. The macOS-only UI and playback engine have not yet been compiled or run on a macOS runner by the author of this package. The first GitHub run is required to verify the complete app and installer. The artwork used in design mockups is not bundled; real track artwork is read from local music files.

## Source layout

- `Sources/Soundlane/` — SwiftUI, AppKit and AVFoundation player
- `Sources/SoundlaneCore/` — queue logic, themes and time formatting
- `Tests/` — core unit tests
- `Resources/` — flat vector icon, PNG and bundle metadata
- `scripts/build.sh` — universal app assembly and DMG packaging
- `.github/workflows/build.yml` — build, test, artifacts and tagged releases
