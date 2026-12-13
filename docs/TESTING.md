# macOS verification checklist — v1.0.5

Run the GitHub workflow before installing. Verify unit tests, universal architectures, ad-hoc signature, mounted DMG contents, and checksum all pass. The workflow checks the existence of the saved Finder layout, not its visual rendering.

On a Mac running macOS 14 or newer:

1. Open the DMG: confirm the light gray background, title, subtitle, arrow, actual app and Applications shortcut are arranged as intended. Drag to Applications and eject.
2. Open Soundlane: confirm approximately 460 × 390 pt, one title-bar row, and the new flat music-note waveform icon. Confirm the smaller mark in the title bar and settings. First launch defaults to 390 points expanded; later launches restore the last expanded height.
3. Import a local audio file and folder. Test play, pause, next, previous, shuffle, repeat, favorite, track menu, and settings with single clicks. A click on a track starts playback; clicking it again during playback must not restart it. Check activation clicks on macOS 15+; macOS 14 may retain ordinary activation behavior.
4. While playing, drag the seek knob and release; confirm playback seeks once. Click the bar to seek directly.
5. Drag the bottom edge of the expanded window to approximately 500 points high. Check only the height changes; drag the side edges and corners to confirm width remains 460 points and there are no gray margins. Collapse and expand repeatedly: the top-left corner should stay fixed (unless screen bounds require adjustment), playback should continue, and the saved height should return. Collapsed height should be 216 points, with no manual resizing. Check the green button is gray/disabled, Option-clicking it and double-clicking the title bar cannot zoom, and full-screen shortcuts and system tiling cannot enlarge the player horizontally. Check the 8-point gap below the playlist header. Quit/relaunch while collapsed, then expand and confirm the previous height. Test moving to another display and close/reopen via Dock.
6. Try all six accent colors and Light, Dark, System modes. Verify neutral backgrounds and saved settings; switch macOS appearance in System Settings while System is selected, without reopening Soundlane. Verify the player, title bar, settings popover and separate Settings window all follow it. Switch Dark → System while macOS is light, then Light → System while macOS is dark.
7. Check the Release page: one release per version, DMG and SHA256SUMS.txt attached, and no duplicate version release on a rerun.

Portable tests cover layout arithmetic, queue logic, folder enumeration, time formatting and theme/appearance values; they cannot validate AppKit events, Finder rendering or real audio playback.
