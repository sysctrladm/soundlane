import AppKit
import SwiftUI
import SoundlaneCore

@MainActor final class WindowLayoutState: ObservableObject {
    @Published private(set) var expanded: Bool
    var onToggle: (() -> Void)?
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
    private let layout = WindowLayoutState()
    private var window: PlayerPanel?
    private var settings: NSWindow?
    private var adjusting = false
    private let defaults = UserDefaults.standard
    private var preferredHeight: CGFloat {
        get { CGFloat(defaults.object(forKey: "expandedPlayerHeight") as? Double ?? Double(PlayerLayout.expandedHeight)) }
        set { defaults.set(Double(newValue), forKey: "expandedPlayerHeight") }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        player.appearance.applyToApplication()
        installMenus()
        openPlayer()
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationWillTerminate(_ notification: Notification) { player.save() }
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
        let height = layout.expanded ? PlayerLayout.restoredHeight(preferredHeight, available: screen.height) : PlayerLayout.compactHeight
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
        let host = NSHostingView(rootView: PlayerView(player: player, layout: layout))
        // Otherwise NSHostingView can rewrite contentMinSize/contentMaxSize.
        host.sizingOptions = []
        panel.contentView = host
        window = panel
        panel.delegate = self
        layout.onToggle = { [weak self] in self?.applyPlaylistHeight() }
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
    }
    private func availableHeight(_ window: NSWindow) -> CGFloat {
        (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 720
    }
    private func setConstraints(_ window: NSWindow) {
        let bounds = PlayerLayout.heightBounds(expanded: layout.expanded, available: availableHeight(window))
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
        if !layout.expanded { preferredHeight = window.frame.height }
        let screen = (window.screen ?? NSScreen.main)?.visibleFrame
        let available = screen.map { max(PlayerLayout.minimumExpandedHeight, window.frame.maxY - $0.minY) } ?? availableHeight(window)
        let height = layout.expanded ? PlayerLayout.restoredHeight(preferredHeight, available: available) : PlayerLayout.compactHeight
        let oldFrame = window.frame
        window.minSize = NSSize(width: PlayerLayout.width, height: PlayerLayout.compactHeight)
        window.maxSize = NSSize(width: PlayerLayout.width, height: PlayerLayout.maximumExpandedHeight)
        var target = PlayerLayout.resizedFrame(oldFrame, width: PlayerLayout.width, height: height)
        if let screen { target.origin.y = max(screen.minY, min(target.minY, screen.maxY - height)) }
        window.setFrame(target, display: true, animate: false)
        setConstraints(window)
    }
    func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool { false }
    func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        guard sender === window else { return frameSize }
        return PlayerLayout.constrainedSize(frameSize, expanded: layout.expanded, available: availableHeight(sender))
    }
    func windowDidResize(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window, !adjusting else { return }
        adjusting = true
        defer { adjusting = false }
        let size = PlayerLayout.constrainedSize(panel.frame.size, expanded: layout.expanded, available: availableHeight(panel))
        if panel.frame.size != size {
            panel.setFrame(PlayerLayout.resizedFrame(panel.frame, width: size.width, height: size.height), display: true)
        }
        if layout.expanded { preferredHeight = size.height }
        disableZoom(panel)
    }
    func windowDidBecomeKey(_ notification: Notification) {
        if let panel = notification.object as? NSWindow, panel === window { disableZoom(panel) }
    }
    func windowDidChangeScreen(_ notification: Notification) {
        guard let panel = notification.object as? NSWindow, panel === window, !adjusting else { return }
        adjusting = true
        defer { adjusting = false }
        setConstraints(panel)
        let size = PlayerLayout.constrainedSize(panel.frame.size, expanded: layout.expanded, available: availableHeight(panel))
        if panel.frame.size != size { panel.setFrame(PlayerLayout.resizedFrame(panel.frame, width: size.width, height: size.height), display: true) }
    }
    func windowWillClose(_ notification: Notification) { player.save() }

    @objc private func showSettings() {
        if settings == nil {
            let host = NSHostingView(rootView: ThemeSettings(player: player))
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
    @objc private func addFiles() { player.choose() }
    @objc private func addFolder() { player.choose(folder: true) }
    @objc private func playPause() { player.toggle() }
    @objc private func nextTrack() { player.next() }
    @objc private func previousTrack() { player.previous() }
    @objc private func toggleShuffle() { player.shuffle.toggle() }
    @objc private func cycleRepeat() { player.repeatMode = player.repeatMode.next }
    @objc private func selectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let value = Theme(rawValue: raw) { player.theme = value }
    }
    @objc private func selectAppearance(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let value = Appearance(rawValue: raw) { player.appearance = value }
    }
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(playPause): item.title = player.playing ? "Pause" : "Play"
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
        let app = menu("Soundlane")
        add(app, "About Soundlane", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), target: NSApp)
        app.addItem(.separator())
        add(app, "Settings…", #selector(showSettings), key: ",")
        app.addItem(.separator())
        add(app, "Hide Soundlane", #selector(NSApplication.hide(_:)), key: "h", target: NSApp)
        add(app, "Hide Others", #selector(NSApplication.hideOtherApplications(_:)), key: "h", modifiers: [.command, .option], target: NSApp)
        add(app, "Show All", #selector(NSApplication.unhideAllApplications(_:)), target: NSApp)
        app.addItem(.separator())
        add(app, "Quit Soundlane", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp)
        let file = menu("File")
        add(file, "Add Files…", #selector(addFiles), key: "o")
        add(file, "Add Folder…", #selector(addFolder), key: "o", modifiers: [.command, .shift])
        file.addItem(.separator())
        add(file, "Close Window", #selector(NSWindow.performClose(_:)), key: "w", responder: true)
        let playback = menu("Playback")
        add(playback, "Play", #selector(playPause), key: " ", modifiers: [])
        add(playback, "Next Track", #selector(nextTrack), key: "\u{F703}")
        add(playback, "Previous Track", #selector(previousTrack), key: "\u{F702}")
        add(playback, "Shuffle", #selector(toggleShuffle))
        add(playback, "Repeat", #selector(cycleRepeat))
        let theme = menu("Theme")
        for value in Theme.allCases { add(theme, value.name, #selector(selectTheme(_:))).representedObject = value.rawValue }
        theme.addItem(.separator())
        for value in Appearance.allCases { add(theme, value.name, #selector(selectAppearance(_:))).representedObject = value.rawValue }
        let windows = menu("Window")
        add(windows, "Minimize", #selector(NSWindow.performMiniaturize(_:)), key: "m", responder: true)
        add(windows, "Show Player", #selector(openPlayer))
        NSApp.windowsMenu = windows
        NSApp.mainMenu = bar
    }
}
