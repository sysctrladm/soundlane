-- Finder writes the disk image's persistent layout and background alias.
on run argv
    set volumeName to item 1 of argv
    with timeout of 60 seconds
        tell application "Finder"
            launch
            tell disk volumeName
                open
                set w to container window
                set current view of w to icon view
                set toolbar visible of w to false
                set statusbar visible of w to false
                set bounds of w to {180, 180, 820, 558}
                set v to icon view options of w
                set arrangement of v to not arranged
                set icon size of v to 88
                set text size of v to 13
                set background picture of v to file ".background:background.png"
                set position of item "Soundlane.app" of w to {160, 177}
                set position of item "Applications" of w to {480, 177}
                close w
                open
                delay 2
                update without registering applications
                delay 2
                close container window
            end tell
        end tell
    end timeout
end run
