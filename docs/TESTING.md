# macOS verification checklist — v1.0.4

Run the GitHub workflow before installing. Verify unit tests, universal architectures, ad-hoc signature, mounted DMG contents, and checksum all pass. The workflow checks the existence of the saved Finder layout, not its visual rendering.

On a Mac running macOS 14 or newer:

1. Open the DMG: confirm the light gray background, title, subtitle, arrow, actual app and Applications shortcut are arranged as intended. Drag to Applications and eject.
2. Open Soundlane: confirm approximately 460 × 390 pt, one title-bar row, and the flat icon. The first window resets the prior size.
3. Import a local audio file and folder. Test play, pause, next, previous, shuffle, repeat, favorite, track menu, and settings with single clicks. A click on a track starts playback; clicking it again during playback must not restart it. Check activation clicks on macOS 15+; macOS 14 may retain ordinary activation behavior.
4. While playing, drag the seek knob and release; confirm playback seeks once. Click the bar to seek directly.
5. Collapse and expand repeatedly. Confirm the top-left corner and width stay constant, playback continues, and the expanded height returns to 390 points. Check the green button is disabled, Window > Zoom cannot enlarge the player, full-screen shortcuts do not enter full screen, and dragging window edges cannot resize it. Check the 8-point space below the playlist header. Quit and relaunch while collapsed.
6. Try all six accent colors and Light, Dark, System modes. Verify neutral backgrounds and saved settings; switch macOS appearance in System Settings while System is selected, without reopening Soundlane. Verify the player, title bar, settings popover and separate Settings window all follow it. Switch Dark → System while macOS is light, then Light → System while macOS is dark.
7. Check the Release page: one release per version, DMG and SHA256SUMS.txt attached, and no duplicate version release on a rerun.

Portable tests cover layout arithmetic, queue logic, folder enumeration, time formatting and theme/appearance values; they cannot validate AppKit events, Finder rendering or real audio playback.
