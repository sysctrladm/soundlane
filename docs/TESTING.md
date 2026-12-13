# macOS verification checklist — v1.0.3

Run the GitHub workflow before installing. Verify unit tests, universal architectures, ad-hoc signature, mounted DMG contents, and checksum all pass. The workflow checks the existence of the saved Finder layout, not its visual rendering.

On a Mac running macOS 14 or newer:

1. Open the DMG: confirm the light gray background, title, subtitle, arrow, actual app and Applications shortcut are arranged as intended. Drag to Applications and eject.
2. Open Soundlane: confirm approximately 460 × 390 pt, one title-bar row, and the flat icon. The first window resets the prior size.
3. Import a local audio file and folder. Test play, pause, next, previous, shuffle, repeat, favorite, track menu, and settings with single clicks. A click on a track starts playback; clicking it again during playback must not restart it. Check activation clicks on macOS 15+; macOS 14 may retain ordinary activation behavior.
4. While playing, drag the seek knob and release; confirm playback seeks once. Click the bar to seek directly.
5. Collapse and expand repeatedly. Confirm the top-left corner and width stay constant, playback continues, and the expanded height restores. Resize the expanded window, collapse, and expand again. Quit and relaunch while collapsed.
6. Try all six accent colors and Light, Dark, System modes. Verify neutral backgrounds and saved settings; switch the system appearance while System is selected.
7. Check the Release page: one release per version, DMG and SHA256SUMS.txt attached, and no duplicate version release on a rerun.

Portable tests cover layout arithmetic, queue logic, folder enumeration, time formatting and theme/appearance values; they cannot validate AppKit events, Finder rendering or real audio playback.
