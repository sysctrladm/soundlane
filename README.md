<div align="center">
  <img src="Resources/AppIcon.png" width="128" alt="Soundlane icon">
  <h1>Soundlane</h1>
  <p><strong>A simple, beautiful local music player for macOS.</strong></p>
  <p>Play your music. Your files, your Mac.</p>
  <p>
    <a href="https://github.com/sysctrladm/soundlane/releases/latest"><img src="https://img.shields.io/github/v/release/sysctrladm/soundlane?style=flat-square&label=release" alt="Latest release"></a>
    <a href="https://github.com/sysctrladm/soundlane/actions/workflows/build.yml"><img src="https://img.shields.io/github/actions/workflow/status/sysctrladm/soundlane/build.yml?branch=main&style=flat-square&label=build" alt="Build status"></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-222222?style=flat-square" alt="macOS 14 or later">
    <img src="https://img.shields.io/badge/architecture-Universal-222222?style=flat-square" alt="Universal architecture">
    <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?style=flat-square" alt="SwiftUI">
  </p>
  <p><a href="https://github.com/sysctrladm/soundlane/releases/latest"><strong>Download</strong></a> · <a href="#features">Features</a> · <a href="#installation">Installation</a> · <a href="https://github.com/sysctrladm/soundlane/issues">Report an issue</a></p>
</div>

---

## Overview

Soundlane is a native, lightweight music player focused on the files already on your Mac. No streaming service, login, advertisements or third-party runtime packages. Just a compact player, a playlist and your music.

<div align="center">
  <img src="docs/design-reference.png" width="760" alt="Soundlane player and theme panel design concept">
  <p><sub>Original player/theme concept (design mockup; predates the v1.0.5 icon, not a screenshot).</sub></p>
</div>

## Features

- **Native macOS:** SwiftUI, AppKit and AVFoundation; Apple Silicon and Intel in one app.
- **Local playback:** add audio files or folders; drag and drop into the player.
- **Playback controls:** play, pause, previous, next, seek, volume, shuffle and repeat.
- **Album information:** embedded artwork, track title, artist and duration.
- **Playlist:** collapse to a compact player, expand or resize vertically, sort, reorder, remove and filter favorites.
- **Personalization:** six accent themes, independent Light, Dark and System appearance settings.
- **Persistence:** restores your playlist, favorites, last track and position without automatically playing on launch.

## Themes

| Ocean | Amethyst | Emerald | Ruby | Amber | Graphite |
|:---:|:---:|:---:|:---:|:---:|:---:|
| 🔵 | 🟣 | 🟢 | 🔴 | 🟠 | ⚪ |
| `#098BEA` | `#985CE9` | `#15BF75` | `#EF4555` | `#F6A31A` | `#ADB5C1` |

Ocean is the default accent for new installations. Dark mode always has a black background; Light is neutral white, and System follows macOS. Accent colors never tint the background. The app icon always stays flat black and white.

## Installation

1. Download `Soundlane-Universal.dmg` from [Releases](https://github.com/sysctrladm/soundlane/releases/latest).
2. Open the disk image and drag **Soundlane.app** into **Applications**.
3. Eject the disk image and launch Soundlane from Applications.

> Current builds are ad-hoc signed, not Developer ID signed or notarized. macOS may block a downloaded app. Review the source and install only from the official release page; do not disable Gatekeeper globally.

## Requirements

| | |
|---|---|
| Operating system | macOS 14 Sonoma or later |
| Processor | Apple Silicon or Intel (Universal) |
| Internet | Not required for playback |
| Audio | MP3, FLAC, AAC/M4A, WAV, AIFF, ALAC and other OS-supported audio formats |
| Bundle identifier | `ir.rootprompt.soundlane` |

Audio decoding depends on AVFoundation; damaged or unsupported files are reported rather than converted.

## Keyboard shortcuts

The following are the default shortcuts. Open **Soundlane → Keyboard Shortcuts…** or the player’s theme menu to customize any of them. Click a key combination, press the new keys, and use Escape to cancel. Duplicate shortcuts and reserved app commands are rejected. **Reset to Defaults** restores the entire default set; changes are saved automatically. Shortcuts work while Soundlane is active, not system-wide. macOS can intercept system shortcuts before Soundlane receives them.

| Shortcut | Action |
|---|---|
| Space | Play / pause |
| ⌘ O | Add files |
| ⌘ ⇧ O | Add folder |
| ⌘ → | Next track |
| ⌘ ← | Previous track |
| ⌥ ← / → | Seek backward / forward 5 seconds |
| ⌘ ↑ / ↓ | Raise / lower volume by 5% |
| ⌘ ⇧ S | Toggle shuffle |
| ⌘ ⇧ R | Cycle repeat |
| ⌘ D | Toggle current track favorite |
| ⌘ L | Collapse / expand playlist |
| ⌘ , | Settings |
| ⌘ M | Minimize |
| ⌘ W | Close window (follows On Window Close for the main player) |
| ⌘ Q | Quit |

Hover over player controls for their shortcuts. Commands also appear in the macOS menu bar. Closing the main player stops playback and saves its last position; closing only Settings leaves the player running.

## Privacy

Soundlane uses local files only. No analytics, accounts or network requests in the player. The playlist and favorites are stored in `~/Library/Application Support/Soundlane/Library.json`; appearance and playback settings use macOS preferences. Music files are not copied or deleted by playlist actions.

## Build and release

No Xcode, Homebrew or additional build tools are required on your Mac. Push the source to GitHub; the included workflow uses the macOS 15 runner and Xcode 16.4, runs unit tests, builds both architectures, creates and verifies a styled DMG, and uploads it as an artifact.

### Updating an existing repository

The v1.0.9 source archive has project files at its root. Run these commands **inside your existing Soundlane Git repository**, after saving any local changes:

```sh
cd ~/Downloads/Soundlane
git pull --ff-only origin main
unzip -o ~/Downloads/Soundlane-1.0.9-source.zip
git add .
git commit -m "Release v1.0.9"
git push origin main
```

### Automatic releases

A successful build on `main` publishes the version in `Resources/Info.plist` to GitHub Releases with the universal DMG and generated notes. A previously published version is left unchanged. Pull requests never publish. To publish a new version, increment `CFBundleShortVersionString` and `CFBundleVersion` in the plist before pushing. Manual workflow dispatch on `main` is also supported. No manual tag is needed.

The workflow requires GitHub Actions to be enabled and permission to write release contents. The native build and DMG styling are performed on GitHub; a GUI-capable Finder session on the macOS runner is needed to save the layout. If styling fails, the job stops instead of publishing an unstyled installer.

## v1.0.9 changes

- Mailane-style installer opens at a target 640 × 380-point Finder window, with 96-point icons and the existing 640 × 350-point background. Finder controls its own resize and zoom buttons.
- Main player remains vertically resizable at a fixed 460-point width when expanded. Native zoom and full-screen actions are blocked, and the disabled zoom button is refreshed when the application or window becomes active.
- Keep the DMG detachment reliability fix and publish only the DMG, without a checksum text file.

### Previous v1.0.8 changes

- Keyboard Shortcuts uses the same neutral background, appearance and selected accent as the player.
- **On Window Close** in Settings: Quit Application, Continue in Background, or Ask Every Time (default). The selection is saved locally. Reopen the hidden player via its Dock icon or Window → Show Player. Command-W follows the preference on the main window; Command-Q always quits. Auxiliary windows close independently. A cancelled close confirmation leaves playback untouched.

### Previous v1.0.7 changes

- Double the playlist bottom margin to 16 points.
- Animated now-playing waveform and smooth play/pause symbol transitions; respects Reduce Motion. The waveform is decorative, not an audio level meter.
- Customizable keyboard shortcuts with conflict checking, persistence, synchronized menus and hover hints, and reset to defaults.

- Playlist uses 8-point top and side insets and a 16-point bottom inset, with 32-point track rows and subtle selection highlights. Short playlists fit their contents automatically; manually resize vertically if more space is desired.
- Red close button and Command-W on the main player ask whether to quit or continue in the background by default (configurable in v1.0.8). Settings closes independently.
- Shared native keyboard shortcuts and hover hints for playback, seeking, volume, playlist, favorites and settings.
- Guard against invalid saved volume or audio positions, invalid audio duration and stale playback state after a failed automatic track transition.
- Prevent clearing the library mid-import, cap shuffle history and remove deleted tracks from that history.
- Preserve the v1.0.5 icon, title bar, vertical-only window resizing and automatic releases.

### Previous v1.0.5 improvements

- Selected flat monochrome music-note and waveform icon for Dock, Finder, settings and README.
- Smaller 19 × 13-point title-bar mark, with foreground color adapting to appearance.
- Native AppKit-owned main window; SwiftUI continues to render the player and settings.
- Fixed width of 460 points. Expanded height is adjustable from 265 points (317 for an empty playlist) up to the lesser of 720 points and the visible screen height (subject to the minimum); collapsed height is 216 points.
- Native zoom button disabled; zoom and full-screen actions blocked. Only vertical manual resizing is allowed while expanded.
- Remembers manually adjusted expanded height and playlist visibility, while preserving playback during resizing. Changes in visible track count restore the automatic fit.
- Existing installer, release automation and bundle identifier retained.

### Previous v1.0.4 improvements

- One app-wide appearance override; System clears the override and follows macOS.
- 8-point gap below the playlist header.
- Attempted to lock the window against zoom and full screen (superseded by v1.0.5 native window ownership).

### Previous v1.0.3 improvements

- 460-point fixed width; empty expanded player 390 points, one track 265 points, up to five visible rows by default; 216-point collapsed target.
- Top-anchored playlist resizing.
- Full button hit areas, separate playlist actions, activation events on macOS 15+ and seek on drag release.
- Custom DMG background and drag-to-Applications installer.
- Automatic versioned releases and simplified source updates.

## Project structure

```text
Soundlane/
├── .github/workflows/build.yml
├── Resources/            # App icon, installer background, bundle metadata
├── Sources/Soundlane/    # Native player and interface
├── Sources/SoundlaneCore/# Queue, layout and file discovery
├── Tests/                # Portable unit tests
├── scripts/             # Universal build and DMG layout
└── docs/                # Design reference
```

---

<div align="center">
  <p>Developed by <a href="https://github.com/sysctrladm">RootPrompt</a>.</p>
  <p><a href="https://github.com/sysctrladm/portlane">Portlane</a> · <strong>Soundlane</strong></p>
  <p><sub>Designed for your Mac.</sub></p>
</div>
