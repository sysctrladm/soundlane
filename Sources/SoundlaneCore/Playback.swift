import Foundation

public enum Theme: String, CaseIterable, Codable, Identifiable {
    case graphite, ocean, amethyst, emerald, ruby, amber
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
    public var rgb: UInt32 {
        switch self {
        case .graphite: return 0xF5F5F5
        case .ocean: return 0x3B82F6
        case .amethyst: return 0xA78BFA
        case .emerald: return 0x34D399
        case .ruby: return 0xFB606B
        case .amber: return 0xFBBF24
        }
    }
}
public enum RepeatMode: String, CaseIterable, Codable {
    case off, all, one
    public var next: Self { switch self { case .off: return .all; case .all: return .one; case .one: return .off } }
}
public enum Queue {
    public static func next<T: Equatable>(in items: [T], current: T?, repeatMode: RepeatMode, shuffle: Bool, automatic: Bool) -> T? {
        guard !items.isEmpty else { return nil }
        guard let current, let index = items.firstIndex(of: current) else { return items.first }
        if automatic && repeatMode == .one { return current }
        if shuffle { return items.filter { $0 != current }.randomElement() ?? (repeatMode == .off ? nil : current) }
        if index + 1 < items.count { return items[index + 1] }
        return repeatMode == .all ? items.first : nil
    }
    public static func previous<T: Equatable>(in items: [T], current: T?, repeatMode: RepeatMode) -> T? {
        guard !items.isEmpty else { return nil }
        guard let current, let index = items.firstIndex(of: current) else { return items.first }
        return index > 0 ? items[index - 1] : (repeatMode == .all ? items.last : items.first)
    }
    public static func time(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < Double(Int.max) else { return "0:00" }
        let n = Int(seconds)
        return n >= 3600 ? String(format: "%d:%02d:%02d", n/3600, n/60%60, n%60) : String(format: "%d:%02d", n/60, n%60)
    }
}
