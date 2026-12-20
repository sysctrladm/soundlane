import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public enum Theme: String, CaseIterable, Codable, Identifiable {
    case ocean, amethyst, emerald, ruby, amber, graphite
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
    public var rgb: UInt32 {
        switch self {
        case .graphite: return 0xADB5C1
        case .ocean: return 0x098BEA
        case .amethyst: return 0x985CE9
        case .emerald: return 0x15BF75
        case .ruby: return 0xEF4555
        case .amber: return 0xF6A31A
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
        return n >= 3600 ? String(format: "%lld:%02lld:%02lld", Int64(n/3600), Int64(n/60%60), Int64(n%60)) : String(format: "%lld:%02lld", Int64(n/60), Int64(n%60))
    }
}


public enum Appearance: String, CaseIterable, Codable, Identifiable {
    case light, dark, system
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
}

public enum CloseBehavior: String, CaseIterable, Codable, Identifiable {
    case quit, background, ask
    public var id: String { rawValue }
    public static let defaultBehavior: Self = .ask
    public static func restored(_ raw: String?) -> Self { raw.flatMap(Self.init(rawValue:)) ?? defaultBehavior }
    public var title: String {
        switch self {
        case .quit: return "Quit Application"
        case .background: return "Continue in Background"
        case .ask: return "Ask Every Time"
        }
    }
    public var detail: String {
        switch self {
        case .quit: return "Stop playback and exit Soundlane."
        case .background: return "Close the window and keep playing music."
        case .ask: return "Choose whether to quit or continue playing."
        }
    }
}

public enum PlayerLayout {
    public static let width: CGFloat = 460
    public static let minimumWidth: CGFloat = width
    public static let titleHeight: CGFloat = 32
    public static let nowPlayingHeight: CGFloat = 148
    public static let playlistHeaderHeight: CGFloat = 34
    public static let artworkSize: CGFloat = 112
    public static let playSize: CGFloat = 38
    public static let rowHeight: CGFloat = 32
    public static let chromeInset: CGFloat = 8
    public static let headerIconWidth: CGFloat = 30
    public static let playerInset: CGFloat = chromeInset + 13
    public static let panelInset: CGFloat = 16
    public static let playlistInset: CGFloat = 8
    public static let rowSpacing: CGFloat = 2
    public static let playlistTopSpacing: CGFloat = playlistInset
    public static let playlistBottomSpacing: CGFloat = 2 * playlistInset
    public static let compactHeight: CGFloat = titleHeight + nowPlayingHeight + playlistHeaderHeight + 2
    public static let expandedHeight: CGFloat = 390
    public static let playlistDividerHeight: CGFloat = 1
    public static let minimumExpandedHeight: CGFloat = compactHeight + playlistDividerHeight + playlistTopSpacing + playlistBottomSpacing + rowHeight
    public static let emptyMinimumHeight: CGFloat = compactHeight + 101
    public static let automaticVisibleRows = 5
    // Include the larger bottom inset in the fitted height, even for a single row.
    public static func automaticHeight(trackCount: Int) -> CGFloat {
        guard trackCount > 0 else { return expandedHeight }
        let rows = CGFloat(min(trackCount, automaticVisibleRows))
        return compactHeight + playlistDividerHeight + playlistTopSpacing + playlistBottomSpacing + rows * rowHeight + (rows - 1) * rowSpacing
    }
    public static let maximumExpandedHeight: CGFloat = 720
    public static func height(expanded: Bool) -> CGFloat { expanded ? expandedHeight : compactHeight }
    // Preserve the top-left corner when changing playlist visibility.
    public static func resizedFrame(_ frame: CGRect, width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: frame.maxY - height, width: width, height: height)
    }
    public static func heightBounds(expanded: Bool, available: CGFloat, trackCount: Int? = nil) -> ClosedRange<CGFloat> {
        guard expanded else { return compactHeight...compactHeight }
        let usable = available.isFinite ? available : maximumExpandedHeight
        let minimum = trackCount == 0 ? emptyMinimumHeight : minimumExpandedHeight
        let upper = max(minimum, min(maximumExpandedHeight, usable))
        return minimum...upper
    }
    public static func constrainedSize(_ proposed: CGSize, expanded: Bool, available: CGFloat, trackCount: Int? = nil) -> CGSize {
        let bounds = heightBounds(expanded: expanded, available: available, trackCount: trackCount)
        let height = proposed.height.isFinite ? proposed.height : Self.height(expanded: expanded)
        return CGSize(width: width, height: min(bounds.upperBound, max(bounds.lowerBound, height)))
    }
    public static func restoredHeight(_ saved: CGFloat, available: CGFloat) -> CGFloat {
        let preferred = saved.isFinite && saved >= minimumExpandedHeight ? saved : expandedHeight
        return constrainedSize(CGSize(width: width, height: preferred), expanded: true, available: available).height
    }
    public static func playlistHeight(trackCount: Int, manualHeight: CGFloat?, available: CGFloat) -> CGFloat {
        let preferred = manualHeight.flatMap { $0.isFinite && $0 >= compactHeight ? $0 : nil } ?? automaticHeight(trackCount: trackCount)
        return constrainedSize(CGSize(width: width, height: preferred), expanded: true, available: available, trackCount: trackCount).height
    }
}

// Keep numeric animation work outside SwiftUI's result builder.
public enum WaveAnimation {
    public static let baseHeights: [Double] = [6, 11, 18, 11, 6]

    public static func height(at index: Int, time: Double?) -> Double {
        guard baseHeights.indices.contains(index) else { return 0 }
        let base: Double = baseHeights[index]
        guard let time = time, time.isFinite else { return base }
        let phaseIndex: Double = Double(index)
        let speed: Double = 6.0 + phaseIndex * 0.7
        let period: Double = 2.0 * Double.pi / speed
        let phase: Double = time.truncatingRemainder(dividingBy: period) * speed + phaseIndex * 1.8
        let oscillation: Double = 0.5 + 0.5 * sin(phase)
        let fraction: Double = 0.35 + 0.65 * oscillation
        return base * fraction
    }
}
