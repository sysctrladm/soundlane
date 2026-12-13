import Foundation

/// Shared by the native menu commands and the SwiftUI hover hints.
public enum PlayerShortcut: CaseIterable {
    case playPause, previous, next, backward, forward, volumeUp, volumeDown
    case shuffle, repeatMode, favorite, playlist, addFiles, addFolder, settings, close, quit, minimize

    public struct Modifiers: OptionSet {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Self(rawValue: 1)
        public static let shift = Self(rawValue: 2)
        public static let option = Self(rawValue: 4)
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
    public var display: String {
        let prefix = (modifiers.contains(.command) ? "⌘" : "") + (modifiers.contains(.shift) ? "⇧" : "") + (modifiers.contains(.option) ? "⌥" : "")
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
