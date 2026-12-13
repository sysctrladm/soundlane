import Foundation

/// Shared by the native menu commands and the SwiftUI hover hints.
public enum PlayerShortcut: String, CaseIterable, Codable, Identifiable {
    case playPause, previous, next, backward, forward, volumeUp, volumeDown
    case shuffle, repeatMode, favorite, playlist, addFiles, addFolder, settings, close, quit, minimize

    public var id: String { rawValue }

    public struct Modifiers: OptionSet, Codable, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Self(rawValue: 1)
        public static let shift = Self(rawValue: 2)
        public static let option = Self(rawValue: 4)
        public static let control = Self(rawValue: 8)
    }
    public var key: String {
        switch self {
        case .playPause: return " "
        case .previous, .backward: return "\u{F702}"
        case .next, .forward: return "\u{F703}"
        case .volumeUp: return "\u{F700}"
        case .volumeDown: return "\u{F701}"
        case .shuffle: return "s"
        case .repeatMode: return "r"
        case .favorite: return "d"
        case .playlist: return "l"
        case .addFiles, .addFolder: return "o"
        case .settings: return ","
        case .close: return "w"
        case .quit: return "q"
        case .minimize: return "m"
        }
    }
    public var modifiers: Modifiers {
        switch self {
        case .playPause: return []
        case .backward, .forward: return [.option]
        case .addFolder, .shuffle, .repeatMode: return [.command, .shift]
        default: return [.command]
        }
    }
    public var defaultBinding: ShortcutBinding { ShortcutBinding(key: key, modifiers: modifiers) }
    public var display: String { defaultBinding.display }
    public func hint(_ label: String) -> String { defaultBinding.hint(label) }
    public var title: String {
        switch self {
        case .playPause: return "Play / Pause"
        case .previous: return "Previous Track"
        case .next: return "Next Track"
        case .backward: return "Seek Back 5 Seconds"
        case .forward: return "Seek Forward 5 Seconds"
        case .volumeUp: return "Volume Up"
        case .volumeDown: return "Volume Down"
        case .shuffle: return "Shuffle"
        case .repeatMode: return "Repeat"
        case .favorite: return "Toggle Favorite"
        case .playlist: return "Toggle Playlist"
        case .addFiles: return "Add Files"
        case .addFolder: return "Add Folder"
        case .settings: return "Settings"
        case .close: return "Close Window"
        case .quit: return "Quit Soundlane"
        case .minimize: return "Minimize"
        }
    }
}

public struct ShortcutBinding: Codable, Equatable, Hashable {
    public let key: String
    public let modifiers: PlayerShortcut.Modifiers
    public init(key: String, modifiers: PlayerShortcut.Modifiers) {
        self.key = key.lowercased()
        self.modifiers = modifiers
    }
    public var isSupported: Bool {
        let supported = "abcdefghijklmnopqrstuvwxyz0123456789 ,.;/[]-='\\`"
        let arrows = ["\u{F700}", "\u{F701}", "\u{F702}", "\u{F703}"]
        guard modifiers.rawValue & ~15 == 0 else { return false }
        guard key == key.lowercased(), key.count == 1, supported.contains(key) || arrows.contains(key) else { return false }
        // Avoid stealing normal text input; Space remains available for playback.
        return key == " " || !modifiers.intersection([.command, .option, .control]).isEmpty
    }
    public var display: String {
        let prefix = (modifiers.contains(.control) ? "⌃" : "") + (modifiers.contains(.command) ? "⌘" : "") + (modifiers.contains(.shift) ? "⇧" : "") + (modifiers.contains(.option) ? "⌥" : "")
        let symbol: String
        switch key {
        case " ": symbol = "Space"
        case "\u{F702}": symbol = "←"
        case "\u{F703}": symbol = "→"
        case "\u{F700}": symbol = "↑"
        case "\u{F701}": symbol = "↓"
        default: symbol = key.uppercased()
        }
        return prefix + symbol
    }
    public func hint(_ label: String) -> String { "\(label) (\(display))" }
}

public struct ShortcutConfiguration: Codable, Equatable {
    private var overrides: [String: ShortcutBinding] = [:]
    public init() {}
    public func binding(for action: PlayerShortcut) -> ShortcutBinding { overrides[action.rawValue] ?? action.defaultBinding }
    public func validationError(_ binding: ShortcutBinding, for action: PlayerShortcut) -> String? {
        guard binding.isSupported else { return "Use Space or a supported key with Command, Option or Control." }
        if binding == ShortcutBinding(key: "h", modifiers: [.command]) || binding == ShortcutBinding(key: "h", modifiers: [.command, .option]) || binding == ShortcutBinding(key: "`", modifiers: [.command]) {
            return "This shortcut is reserved by macOS."
        }
        if let other = PlayerShortcut.allCases.first(where: { $0 != action && self.binding(for: $0) == binding }) {
            return "Already assigned to \(other.title)."
        }
        return nil
    }
    @discardableResult public mutating func assign(_ binding: ShortcutBinding, to action: PlayerShortcut) -> Bool {
        guard validationError(binding, for: action) == nil else { return false }
        if binding == action.defaultBinding { overrides.removeValue(forKey: action.rawValue) }
        else { overrides[action.rawValue] = binding }
        return true
    }
    public mutating func reset() { overrides.removeAll() }
    public var isValid: Bool {
        overrides.keys.allSatisfy { PlayerShortcut(rawValue: $0) != nil } && PlayerShortcut.allCases.allSatisfy { validationError(binding(for: $0), for: $0) == nil }
    }
}
