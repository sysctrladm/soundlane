-- Finder writes the disk image's persistent layout and background alias.
on run argv
    set volumeName to item 1 of argv
    with timeout of 60 seconds
        tell application "Finder"
            launch
            -- Center on the build machine desktop; Finder may reposition on other displays.
            set desktopBounds to bounds of window of desktop
            set leftEdge to (item 1 of desktopBounds) + (((item 3 of desktopBounds) - (item 1 of desktopBounds) - 640) div 2)
            set topEdge to (item 2 of desktopBounds) + (((item 4 of desktopBounds) - (item 2 of desktopBounds) - 380) div 2)
            set centeredBounds to {leftEdge, topEdge, leftEdge + 640, topEdge + 380}
            tell disk volumeName
                open
                set w to container window
                set current view of w to icon view
                set toolbar visible of w to false
                set statusbar visible of w to false
                -- Mailane reference: 640 x 380 pt Finder window, including title bar.
                set bounds of w to centeredBounds
                set v to icon view options of w
                set arrangement of v to not arranged
                set icon size of v to 96
                set text size of v to 13
                set background picture of v to file ".background:background.png"
                set position of item "Soundlane.app" of w to {160, 172}
                set position of item "Applications" of w to {480, 172}
                close w
                open
                delay 2
                -- Reapply the bounds after Finder has loaded the saved layout.
                set bounds of container window to centeredBounds
                update without registering applications
                delay 2
                close container window
            end tell
        end tell
    end timeout
end run
