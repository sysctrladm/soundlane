# macOS verification checklist — v1.0.26

Run the GitHub workflow before installing. Verify unit tests, universal architectures, ad-hoc signature, mounted DMG contents, and DMG integrity checks all pass. The workflow checks the existence of the saved Finder layout, not its visual rendering.

On a Mac running macOS 14 or newer:

1. Open the DMG: confirm the initial Finder window is approximately 640 × 380 points with 96-point icons (Finder controls subsequent resize/zoom). Confirm the light gray background, title, subtitle, arrow, actual app and Applications shortcut are arranged as intended. Drag to Applications and eject.
2. Open Soundlane: confirm approximately 460 × 390 pt, one title-bar row, and the new flat music-note waveform icon. Confirm the smaller mark in the title bar and settings. An empty playlist defaults to 390 points expanded; one track fits at 273 points and up to five rows are shown automatically. A deliberately resized height is restored until the visible track count changes.
3. Import a local audio file and folder. Test play, pause, next, previous, shuffle, repeat, favorite, track menu, and settings with single clicks. A click on a track starts playback; clicking it again during playback must not restart it. Check activation clicks on macOS 15+; macOS 14 may retain ordinary activation behavior.
4. While playing, drag the seek knob and release; confirm playback seeks once. Click the bar to seek directly.
5. Drag the bottom edge of the expanded window to approximately 500 points high. Check only the height changes; drag the side edges and corners to confirm width remains 460 points and there are no gray margins. Collapse and expand repeatedly: the top-left corner should stay fixed (unless screen bounds require adjustment), playback should continue, and the saved height should return. Collapsed height should be 216 points, with no manual resizing. Check the green button is gray/disabled on launch, after activating another application and returning, and after minimizing and restoring the player, Option-clicking it and double-clicking the title bar cannot zoom, and full-screen shortcuts and system tiling cannot enlarge the player horizontally. Check the 8-point gap below the playlist header. Quit/relaunch while collapsed, then expand and confirm the previous height. Test moving to another display, minimizing and reopening via Dock. Verify a single track has 8-point top and side insets and a 16-point bottom inset (measured below the header divider) and a 32-point row height, without an unused bottom area. Import two tracks and check 2-point row gaps and the same top, side and bottom insets. Import more than five tracks and confirm scrolling; manual vertical resizing may intentionally leave extra space below short lists.
6. Try all six accent colors and Light, Dark, System modes. Verify neutral backgrounds and saved settings; switch macOS appearance in System Settings while System is selected, without reopening Soundlane. Verify the player, title bar, settings popover and separate Settings window all follow it. Switch Dark → System while macOS is light, then Light → System while macOS is dark.
7. Check the Release page: one release per version, only the DMG attached (in addition to GitHub-generated source archives), and no duplicate version release on a rerun.

8. Hover each transport, favorite, seek, add, playlist and settings control; compare the tooltip with the menu shortcut. Test each shortcut in the README, with the player focused and after changing settings. Verify Space plays/pauses and does not also activate a focused control.
9. Close Settings alone: playback continues. Select Quit Application and close the main window while playing: the process exits even if Settings is open. Relaunch and verify the last position is restored without autoplay. Select Continue in Background, close the player and confirm uninterrupted playback and Dock reopen (including with Settings open). Select Ask Every Time; test Cancel, Continue in Background and Quit Application. Test Escape and repeated close clicks while the sheet is open. Check the saved preference after relaunch. Command-W follows the choice on the player; Command-Q always quits (except while explicitly recording a shortcut, where keys are captured).
10. Move the next audio file outside its original location while playing the current track, then let the current track finish. Verify playback stops and shows a useful error, not a stale playing indicator. Attempt to clear during folder import: it should be disabled until import finishes.

11. While music is playing, check the active row waveform moves without changing row geometry; pause and confirm it stops. Check play/pause symbol transitions, then enable macOS Reduce Motion and confirm motion stops.
12. Open Keyboard Shortcuts from both Settings and the application menu. Record Command-P for Play/Pause and verify the menu, hover hint, and actual playback shortcut update. Try assigning a duplicate and Command-H; confirm rejection. Cancel a recording with Escape, close the editor during recording, and reopen; verify no capture remains. Relaunch to verify persistence. Reset all shortcuts and verify Space works again. Check recording does not trigger playback, quit or other commands. Test a modified arrow and a Control combination.

13. Open Keyboard Shortcuts in each appearance and switch accent colors from the Theme menu while the editor is visible. Verify the neutral black/white surfaces, accent highlights and buttons update immediately. Change the system appearance while System is selected. Check contrast in both modes.

Portable tests cover layout arithmetic, queue logic, folder enumeration, time formatting and theme/appearance values; they cannot validate AppKit events, Finder rendering or real audio playback.

Packaging regression checks: `bash scripts/test-dmg-mount.sh` simulates normal detach, busy-but-already-detached, already detached, force fallback, persistent attachment and failed inventory lookup. Real DMG verification remains required on macOS.

- Verify empty playlist has no duplicate Add Music button and header Add and drag-and-drop still work.
- Mount DMG and check initial window position on target display.

- Verify Retina background text is sharp and both TIFF representations retain the same 640 × 350 point content size. Initial window bounds target a 1440 × 900 logical display; Finder may adjust or restore its position on other displays.

14. Compare the playlist list and collapse glyph centers against opposite window edges, in both expanded and collapsed states. Check titlebar menu, track menus, artwork, transport, favorite, theme popover and shortcut editor for balanced spacing and unclipped controls in all appearances.

## Settings and updates

- Verify all six accent selectors and three appearance previews apply immediately in both settings entry points.
- Verify close behavior, volume and keyboard shortcuts still work.
- Verify startup checks are silent when offline or current, and respect the automatic-check toggle and daily interval.
- Verify manual checks show current and offline results inline, and only available updates trigger a dialog; skip suppresses automatic prompts only.
- Verify View Release Notes opens the exact release page and Download Update opens the matching universal DMG URL without installing anything.
- Verify the dialog contains no raw release notes or URLs, shows the installed and available versions, and follows Light, Dark and System appearance.
- Verify Remind Me Later (including Escape) dismisses the dialog and delays automatic checks for 24 hours.

## Settings presentation

- Open Settings using the ellipsis, Soundlane menu and configured Settings shortcut; verify the same anchored popover, with no detached Settings window.
- Verify ellipsis toggle, outside click and Escape dismiss the popover.
- Check for Updates from the native menu with the player hidden or minimized; verify the player returns and the popover shows the shared update status.
- Verify keyboard shortcuts editor and all existing Settings controls remain usable.
