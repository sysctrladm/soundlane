import AppKit
import SwiftUI
import SoundlaneCore

@MainActor final class WindowLayoutState: ObservableObject {
    @Published private(set) var expanded: Bool
    var onToggle: (() -> Void)?
    var onTracksChanged: (() -> Void)?
    init() { expanded = UserDefaults.standard.object(forKey: "playlistExpanded") as? Bool ?? true }
    func toggle() {
        expanded.toggle()
        UserDefaults.standard.set(expanded, forKey: "playlistExpanded")
        onToggle?()
    }
}

// The SwiftUI view no longer owns a WindowGroup. AppKit alone owns its frame,
// sizing policy and native window controls.
private final class PlayerPanel: NSWindow {
    override func zoom(_ sender: Any?) { }
    override func performZoom(_ sender: Any?) { }
    override func toggleFullScreen(_ sender: Any?) { }
}

@main struct SoundlaneApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let controller = SoundlaneController()
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }
}

@MainActor final class SoundlaneController: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    private let player = Player()
    private let shortcuts = ShortcutStore()
    private var shortcutItems: [PlayerShortcut: NSMenuItem] = [:]
    private var shortcutWindow: NSWindow?
    private let layout = WindowLayoutState()
    private var window: PlayerPanel?
    private var settings: NSWindow?
    private var adjusting = false
    private var closePromptActive = false
    private let defaults = UserDefaults.standard
    private var lastTrackCount = 0
    // A new key intentionally discards old oversized v1.0.5 window heights.
    private var preferredHeight: CGFloat? {
        get { (defaults.object(forKey: "manualPlaylistHeightV106") as? Double).map { CGFloat($0) } }
        set {
            if let newValue { defaults.set(Double(newValue), forKey: "manualPlaylistHeightV106") }
            else { defaults.removeObject(forKey: "manualPlaylistHeightV106") }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        player.appearance.applyToApplication()
        shortcuts.onChange = { [weak self] in self?.refreshShortcutMenus() }
        shortcuts.onOpenSettings = { [weak self] in self?.showSettings() }
        shortcuts.onOpenEditor = { [weak self] in self?.showShortcuts() }
        player.onCloseBehaviorChange = { [weak self] in
            guard let self, let window = self.window else { return }
            self.disableZoom(window)
        }
        installMenus()
        openPlayer()
        NSApp.activate(ignoringOtherApps: true)
        UpdateChecker.shared.check()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { player.shutdown() }
    func applicationDidBecomeActive(_ notification: Notification) {
        if let window { disableZoom(window) }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPlayer()
        return true
    }
    @objc private func openPlayer() {
        if let window {
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            disableZoom(window)
            return
        }
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1024, height: 768)
        lastTrackCount = player.visibleTracks.count
        let height = layout.expanded ? PlayerLayout.playlistHeight(trackCount: lastTrackCount, manualHeight: preferredHeight, available: screen.height) : PlayerLayout.compactHeight
        let panel = PlayerPanel(contentRect: NSRect(x: 0, y: 0, width: PlayerLayout.width, height: height),
                                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                backing: .buffered, defer: false)
        panel.title = "Soundlane"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.titlebarSeparatorStyle = .none
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.collectionBehavior = [.fullScreenNone, .fullScreenDisallowsTiling]
        panel.appearance = nil
        let host = NSHostingView(rootView: PlayerView(player: player, layout: layout).environmentObject(shortcuts))
        // Otherwise NSHostingView can rewrite contentMinSize/contentMaxSize.
        host.sizingOptions = []
        panel.contentView = host
        window = panel
        panel.delegate = self
        layout.onToggle = { [weak self] in self?.applyPlaylistHeight() }
        layout.onTracksChanged = { [weak self] in self?.playlistContentChanged() }
        adjusting = true
        panel.setContentSize(NSSize(width: PlayerLayout.width, height: height))
        panel.center()
        setConstraints(panel)
        adjusting = false
        panel.makeKeyAndOrderFront(nil)
        disableZoom(panel)
    }
    private func disableZoom(_ window: NSWindow) {
        window.standardWindowButton(.zoomButton)?.isEnabled = false
        window.standardWindowButton(.closeButton)?.toolTip = shortcuts.hint(.close, player.closeBehavior.title)
        window.standardWindowButton(.miniaturizeButton)?.toolTip = shortcuts.hint(.minimize, "Minimize")
    }
    private func availableHeight(_ window: NSWindow) -> CGFloat {
        (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 720
    }
    private func setConstraints(_ window: NSWindow) {
        let bounds = PlayerLayout.heightBounds(expanded: layout.expanded, available: availableHeight(window), trackCount: player.visibleTracks.count)
        // These are frame dimensions; the full-size content fills the frame.
        // Set max first to permit expansion from the collapsed size.
        window.minSize = NSSize(width: PlayerLayout.width, height: PlayerLayout.compactHeight)
        window.maxSize = NSSize(width: PlayerLayout.width, height: bounds.upperBound)
        window.minSize = NSSize(width: PlayerLayout.width, height: bounds.lowerBound)
        disableZoom(window)
    }
    private func applyPlaylistHeight() {
        guard let window else { return }
        adjusting = true
        defer { adjusting = false }
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame
        let available = screen.map { max(PlayerLayout.minimumExpandedHeight, window.frame.maxY - $0.minY) } ?? availableHeight(window)
        let height = layout.expanded ? PlayerLayout.playlistHeight(trackCount: player.visibleTracks.count, manualHeight: preferredHeight, available: available) : PlayerLayout.compactHeight
        let oldFrame = window.frame
        window.minSize = NSSize(width: PlayerLayout.width, height: PlayerLayout.compactHeight)
        window.maxSize = NSSize(width: PlayerLayout.width, height: PlayerLayout.maximumExpandedHeight)
        var target = PlayerLayout.resizedFrame(oldFrame, width: PlayerLayout.width, height: height)
        if let screen { target.origin.y = max(screen.minY, min(target.minY, screen.maxY - height)) }
        window.setFrame(target, display: true, animate: false)
        setConstraints(window)
    }
    private func playlistContentChanged() {
        guard !player.importing else { return }
        let count = player.visibleTracks.count
        guard count != lastTrackCount else { return }
        lastTrackCount = count
        // Fit the new list; a deliberate drag can set a new manual height.
        preferredHeight = nil
        if layout.expanded { applyPlaylistHeight() }
    }
    func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool { false }
    func windowWillUseStandardFrame(_ window: NSWindow, defaultFrame newFrame: NSRect) -> NSRect { window.frame }
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        guard sender === window else { return frameSize }
        return PlayerLayout.constrainedSize(frameSize, expanded: layout.expanded, available: availableHeight(sender), trackCount: player.visibleTracks.count)
    }
    func windowDidResize(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window, !adjusting else { return }
        adjusting = true
        defer { adjusting = false }
        let size = PlayerLayout.constrainedSize(panel.frame.size, expanded: layout.expanded, available: availableHeight(panel), trackCount: player.visibleTracks.count)
        if panel.frame.size != size {
            panel.setFrame(PlayerLayout.resizedFrame(panel.frame, width: size.width, height: size.height), display: true)
        }
        if layout.expanded && panel.inLiveResize { preferredHeight = size.height }
        disableZoom(panel)
    }
    func windowDidEndLiveResize(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window, layout.expanded, !adjusting else { return }
        preferredHeight = panel.frame.height
        disableZoom(panel)
    }
    func windowDidBecomeKey(_ notification: Notification) {
        if let panel = notification.object as? NSWindow, panel === window { disableZoom(panel) }
    }
    func windowDidDeminiaturize(_ notification: Notification) {
        if let panel = notification.object as? NSWindow, panel === window { disableZoom(panel) }
    }
    func windowDidBecomeMain(_ notification: Notification) {
        if let panel = notification.object as? NSWindow, panel === window { disableZoom(panel) }
    }
    func windowDidChangeScreen(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window, !adjusting else { return }
        adjusting = true
        defer { adjusting = false }
        setConstraints(panel)
        let size = PlayerLayout.constrainedSize(panel.frame.size, expanded: layout.expanded, available: availableHeight(panel), trackCount: player.visibleTracks.count)
        if panel.frame.size != size { panel.setFrame(PlayerLayout.resizedFrame(panel.frame, width: size.width, height: size.height), display: true) }
    }
    // Closing the main window follows the saved preference. Auxiliary
    // windows close independently; explicit Quit always terminates.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender === window else { return true }
        guard !closePromptActive else { return false }
        switch player.closeBehavior {
        case .quit:
            NSApp.terminate(sender)
        case .background:
            hidePlayer(sender)
        case .ask:
            closePromptActive = true
            let alert = NSAlert()
            alert.messageText = "Close Soundlane?"
            alert.informativeText = "Quit the application or keep it running in the background."
            alert.addButton(withTitle: "Continue in Background")
            alert.addButton(withTitle: "Quit Application")
            alert.addButton(withTitle: "Cancel")
            alert.buttons.last?.keyEquivalent = "\u{1b}"
            alert.beginSheetModal(for: sender) { [weak self, weak sender] response in
                Task { @MainActor in
                    guard let self else { return }
                    self.closePromptActive = false
                    guard let sender else { return }
                    if response == .alertFirstButtonReturn { self.hidePlayer(sender) }
                    else if response == .alertSecondButtonReturn { NSApp.terminate(sender) }
                }
            }
        }
        return false
    }
    private func hidePlayer(_ sender: NSWindow) {
        player.save()
        sender.orderOut(nil)
    }

    @objc private func checkForUpdates() {
        showSettings()
        UpdateChecker.shared.check(manual: true)
    }
    @objc private func showSettings() {
        if settings == nil {
            let host = NSHostingView(rootView: ThemeSettings(player: player).environmentObject(shortcuts))
            let size = host.fittingSize
            let panel = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            panel.title = "Soundlane Settings"
            panel.isReleasedWhenClosed = false
            panel.isRestorable = false
            panel.contentView = host
            panel.center()
            settings = panel
        }
        settings?.makeKeyAndOrderFront(nil)
    }
    @objc private func showShortcuts() {
        if shortcutWindow == nil {
            let host = NSHostingView(rootView: ShortcutSettings(player: player, onDone: { [weak self] in self?.shortcutWindow?.performClose(nil) }).environmentObject(shortcuts))
            let panel = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            panel.title = "Soundlane Keyboard Shortcuts"
            panel.titlebarAppearsTransparent = true
            panel.titlebarSeparatorStyle = .none
            panel.backgroundColor = NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .black : .white
            }
            panel.isReleasedWhenClosed = false
            panel.isRestorable = false
            panel.contentView = host
            panel.center()
            shortcutWindow = panel
        }
        shortcutWindow?.makeKeyAndOrderFront(nil)
    }
    private func refreshShortcutMenus() {
        for (action, item) in shortcutItems {
            let binding = shortcuts.binding(action)
            item.keyEquivalent = binding.key
            item.keyEquivalentModifierMask = binding.appKitModifiers
        }
        if let window { disableZoom(window) }
    }
    @objc private func addFiles() { player.choose() }
    @objc private func addFolder() { player.choose(folder: true) }
    @objc private func playPause() { player.toggle() }
    @objc private func nextTrack() { player.next() }
    @objc private func previousTrack() { player.previous() }
    @objc private func toggleShuffle() { player.shuffle.toggle() }
    @objc private func cycleRepeat() { player.repeatMode = player.repeatMode.next }
    @objc private func seekBackward() { player.seekRelative(-5) }
    @objc private func seekForward() { player.seekRelative(5) }
    @objc private func volumeUp() { player.adjustVolume(0.05) }
    @objc private func volumeDown() { player.adjustVolume(-0.05) }
    @objc private func favoriteCurrent() { player.toggleCurrentFavorite() }
    @objc private func togglePlaylist() {
        var transaction = Transaction(); transaction.disablesAnimations = true
        withTransaction(transaction) { layout.toggle() }
    }
    @objc private func selectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let value = Theme(rawValue: raw) { player.theme = value }
    }
    @objc private func selectAppearance(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let value = Appearance(rawValue: raw) { player.appearance = value }
    }
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(playPause): item.title = player.playing ? "Pause" : "Play"; return player.current != nil || !player.visibleTracks.isEmpty
        case #selector(favoriteCurrent): return player.current != nil
        case #selector(seekBackward), #selector(seekForward): return player.current != nil
        case #selector(togglePlaylist): item.title = layout.expanded ? "Collapse Playlist" : "Expand Playlist"
        case #selector(addFiles), #selector(addFolder): return !player.importing
        case #selector(toggleShuffle): item.state = player.shuffle ? .on : .off
        case #selector(cycleRepeat): item.title = "Repeat: \(player.repeatMode.rawValue.capitalized)"
        case #selector(selectTheme(_:)): item.state = (item.representedObject as? String) == player.theme.rawValue ? .on : .off
        case #selector(selectAppearance(_:)): item.state = (item.representedObject as? String) == player.appearance.rawValue ? .on : .off
        default: break
        }
        return true
    }
    private func installMenus() {
        let bar = NSMenu()
        func menu(_ name: String) -> NSMenu {
            let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
            let result = NSMenu(title: name)
            item.submenu = result
            bar.addItem(item)
            return result
        }
        @discardableResult func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "", modifiers: NSEvent.ModifierFlags = [.command], target: AnyObject? = nil, responder: Bool = false) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = responder ? nil : (target ?? self)
            menu.addItem(item)
            return item
        }
        @discardableResult func shortcut(_ menu: NSMenu, _ title: String, _ action: Selector, _ binding: PlayerShortcut, target: AnyObject? = nil, responder: Bool = false) -> NSMenuItem {
            let value = shortcuts.binding(binding)
            let item = add(menu, title, action, key: value.key, modifiers: value.appKitModifiers, target: target, responder: responder)
            shortcutItems[binding] = item
            return item
        }
        let app = menu("Soundlane")
        add(app, "About Soundlane", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), target: NSApp)
        app.addItem(.separator())
        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        updateItem.target = self
        app.addItem(updateItem)
        shortcut(app, "Settings…", #selector(showSettings), .settings)
        add(app, "Keyboard Shortcuts…", #selector(showShortcuts))
        app.addItem(.separator())
        add(app, "Hide Soundlane", #selector(NSApplication.hide(_:)), key: "h", target: NSApp)
        add(app, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), key: "h", modifiers: [.command, .option], target: NSApp)
        add(app, "Show All", #selector(NSApplication.unhideAllApplications(_:)), target: NSApp)
        app.addItem(.separator())
        shortcut(app, "Quit Soundlane", #selector(NSApplication.terminate(_:)), .quit, target: NSApp)
        let file = menu("File")
        shortcut(file, "Add Files…", #selector(addFiles), .addFiles)
        shortcut(file, "Add Folder…", #selector(addFolder), .addFolder)
        file.addItem(.separator())
        shortcut(file, "Close Window", #selector(NSWindow.performClose(_:)), .close, responder: true)
        let playback = menu("Playback")
        shortcut(playback, "Play", #selector(playPause), .playPause)
        shortcut(playback, "Next Track", #selector(nextTrack), .next)
        shortcut(playback, "Previous Track", #selector(previousTrack), .previous)
        shortcut(playback, "Seek Back 5 Seconds", #selector(seekBackward), .backward)
        shortcut(playback, "Seek Forward 5 Seconds", #selector(seekForward), .forward)
        playback.addItem(.separator())
        shortcut(playback, "Shuffle", #selector(toggleShuffle), .shuffle)
        shortcut(playback, "Repeat", #selector(cycleRepeat), .repeatMode)
        shortcut(playback, "Toggle Favorite", #selector(favoriteCurrent), .favorite)
        playback.addItem(.separator())
        shortcut(playback, "Volume Up", #selector(volumeUp), .volumeUp)
        shortcut(playback, "Volume Down", #selector(volumeDown), .volumeDown)
        let theme = menu("Theme")
        for value in Theme.allCases { add(theme, value.name, #selector(selectTheme(_:))).representedObject = value.rawValue }
        theme.addItem(.separator())
        for value in Appearance.allCases { add(theme, value.name, #selector(selectAppearance(_:))).representedObject = value.rawValue }
        let windows = menu("Window")
        shortcut(windows, "Minimize", #selector(NSWindow.performMiniaturize(_:)), .minimize, responder: true)
        shortcut(windows, "Toggle Playlist", #selector(togglePlaylist), .playlist)
        add(windows, "Show Player", #selector(openPlayer))
        NSApp.windowsMenu = windows
        NSApp.mainMenu = bar
    }
}
