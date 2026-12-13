import XCTest
#if canImport(CoreGraphics)
import CoreGraphics
#endif
@testable import SoundlaneCore
final class PlaybackTests: XCTestCase {
    func testQueueBoundaries() {
        XCTAssertNil(Queue.next(in: [1,2], current: 2, repeatMode: .off, shuffle: false, automatic: true))
        XCTAssertEqual(Queue.next(in: [1,2], current: 2, repeatMode: .all, shuffle: false, automatic: true), 1)
        XCTAssertEqual(Queue.next(in: [1,2], current: 1, repeatMode: .one, shuffle: false, automatic: true), 1)
        XCTAssertEqual(Queue.next(in: [1,2], current: 1, repeatMode: .one, shuffle: false, automatic: false), 2)
        XCTAssertEqual(Queue.next(in: [1,2], current: 1, repeatMode: .off, shuffle: true, automatic: false), 2)
        XCTAssertNil(Queue.next(in: [Int](), current: nil, repeatMode: .all, shuffle: true, automatic: true))
        XCTAssertEqual(Queue.previous(in: [1,2], current: 1, repeatMode: .all), 2)
    }
    func testTime() {
        XCTAssertEqual(Queue.time(256), "4:16")
        XCTAssertEqual(Queue.time(3661), "1:01:01")
        XCTAssertEqual(Queue.time(.infinity), "0:00")
    }
    func testFolderImport() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let nested = root.appendingPathComponent("nested", isDirectory: true)
        try fm.createDirectory(at: nested, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let first = root.appendingPathComponent("01.MP3")
        let second = nested.appendingPathComponent("02.flac")
        for file in [first, second, root.appendingPathComponent("ignore.txt"), root.appendingPathComponent(".hidden.mp3")] {
            try Data().write(to: file)
        }
        let actual = AudioFiles.expand([root, first])
        XCTAssertEqual(actual, [first, second].map { $0.standardizedFileURL.resolvingSymlinksInPath() })
        XCTAssertTrue(AudioFiles.expand([root.appendingPathComponent("missing.mp3")]).isEmpty)
    }
    func testAppearanceAndCompactLayout() throws {
        XCTAssertEqual(Appearance.allCases.map(\.rawValue), ["light", "dark", "system"])
        for appearance in Appearance.allCases {
            XCTAssertEqual(try JSONDecoder().decode(Appearance.self, from: JSONEncoder().encode(appearance)), appearance)
        }
        XCTAssertEqual(PlayerLayout.width, 460)
        XCTAssertEqual(PlayerLayout.height(expanded: true), 390)
        XCTAssertEqual(PlayerLayout.height(expanded: false), 216)
        XCTAssertLessThan(PlayerLayout.artworkSize, PlayerLayout.nowPlayingHeight)
    }
    func testPlaylistResizeKeepsTopAndWidth() {
        let initial = CGRect(x: 80, y: 100, width: 460, height: 430)
        let compact = PlayerLayout.resizedFrame(initial, width: initial.width, height: PlayerLayout.compactHeight)
        XCTAssertEqual(compact.minX, initial.minX)
        XCTAssertEqual(compact.maxY, initial.maxY)
        XCTAssertEqual(compact.width, initial.width)
        XCTAssertEqual(PlayerLayout.resizedFrame(compact, width: compact.width, height: initial.height), initial)
        XCTAssertEqual(PlayerLayout.restoredHeight(430, available: 600), 430)
        XCTAssertEqual(PlayerLayout.restoredHeight(430, available: 350), 350)
        XCTAssertEqual(PlayerLayout.restoredHeight(0, available: 600), PlayerLayout.expandedHeight)
    }
    func testPlaylistTopSpacing() {
        XCTAssertEqual(PlayerLayout.playlistTopSpacing, 8)
        XCTAssertGreaterThan(PlayerLayout.playlistTopSpacing, 0)
        XCTAssertEqual(PlayerLayout.height(expanded: false), 216)
        XCTAssertEqual(PlayerLayout.height(expanded: true), 390)
    }
    func testVerticalOnlyResize() {
        XCTAssertEqual(PlayerLayout.constrainedSize(CGSize(width: 900, height: 500), expanded: true, available: 800), CGSize(width: 460, height: 500))
        XCTAssertEqual(PlayerLayout.constrainedSize(CGSize(width: 120, height: 100), expanded: true, available: 800), CGSize(width: 460, height: PlayerLayout.minimumExpandedHeight))
        XCTAssertEqual(PlayerLayout.constrainedSize(CGSize(width: 900, height: 900), expanded: true, available: 600), CGSize(width: 460, height: 600))
        XCTAssertEqual(PlayerLayout.constrainedSize(CGSize(width: 900, height: 900), expanded: true, available: 1000), CGSize(width: 460, height: 720))
        XCTAssertEqual(PlayerLayout.constrainedSize(CGSize(width: 900, height: 500), expanded: false, available: 800), CGSize(width: 460, height: 216))
        XCTAssertEqual(PlayerLayout.restoredHeight(800, available: 1000), 720)
    }
    func testPlaylistInsetsAndHighlight() {
        XCTAssertEqual(PlayerLayout.playlistInset, 8)
        XCTAssertEqual(PlayerLayout.playlistTopSpacing, PlayerLayout.playlistInset)
        XCTAssertEqual(PlayerLayout.playlistBottomSpacing, 16)
        XCTAssertEqual(PlayerLayout.rowHeight, 32)
        XCTAssertEqual(PlayerLayout.rowSpacing, 2)
        XCTAssertEqual(PlayerLayout.expandedHeight, 390)
    }
    func testAutomaticPlaylistHeight() {
        XCTAssertEqual(PlayerLayout.automaticHeight(trackCount: 1), 273)
        XCTAssertEqual(PlayerLayout.automaticHeight(trackCount: 2), 307)
        XCTAssertEqual(PlayerLayout.automaticHeight(trackCount: 5), 409)
        XCTAssertEqual(PlayerLayout.automaticHeight(trackCount: 100), 409)
        XCTAssertEqual(PlayerLayout.automaticHeight(trackCount: 0), 390)
        let content = PlayerLayout.automaticHeight(trackCount: 1) - PlayerLayout.compactHeight - PlayerLayout.playlistDividerHeight - PlayerLayout.rowHeight
        XCTAssertEqual(content, PlayerLayout.playlistTopSpacing + PlayerLayout.playlistBottomSpacing)
        XCTAssertEqual(PlayerLayout.playlistHeight(trackCount: 1, manualHeight: nil, available: 800), 273)
        XCTAssertEqual(PlayerLayout.playlistHeight(trackCount: 1, manualHeight: 450, available: 800), 450)
        XCTAssertEqual(PlayerLayout.playlistHeight(trackCount: 1, manualHeight: 265, available: 800), 273)
        XCTAssertEqual(PlayerLayout.playlistHeight(trackCount: 100, manualHeight: nil, available: 350), 350)
        XCTAssertEqual(PlayerLayout.playlistHeight(trackCount: 0, manualHeight: 265, available: 800), 317)
    }
    func testShortcutBindings() {
        let bindings = PlayerShortcut.allCases.map { "\($0.key):\($0.modifiers.rawValue)" }
        XCTAssertEqual(Set(bindings).count, bindings.count)
        XCTAssertEqual(PlayerShortcut.playPause.hint("Play"), "Play (Space)")
        XCTAssertEqual(PlayerShortcut.next.display, "⌘→")
        XCTAssertEqual(PlayerShortcut.addFolder.display, "⌘⇧O")
        XCTAssertEqual(PlayerShortcut.backward.display, "⌥←")
        XCTAssertEqual(PlayerShortcut.close.display, "⌘W")
        XCTAssertEqual(PlayerShortcut.playlist.display, "⌘L")
    }
    func testCustomShortcutAssignmentAndReset() throws {
        var configuration = ShortcutConfiguration()
        let custom = ShortcutBinding(key: "P", modifiers: [.control, .shift])
        XCTAssertTrue(configuration.isValid)
        XCTAssertTrue(configuration.assign(custom, to: .playPause))
        XCTAssertEqual(configuration.binding(for: .playPause).display, "⌃⇧P")
        XCTAssertEqual(configuration.binding(for: .next), PlayerShortcut.next.defaultBinding)
        let encoded = try JSONEncoder().encode(configuration)
        var restored = try JSONDecoder().decode(ShortcutConfiguration.self, from: encoded)
        XCTAssertTrue(restored.isValid)
        XCTAssertEqual(restored, configuration)
        restored.reset()
        XCTAssertEqual(restored, ShortcutConfiguration())
        XCTAssertEqual(restored.binding(for: .playPause).display, "Space")
    }
    func testShortcutConflictAndReservedKeys() {
        var configuration = ShortcutConfiguration()
        XCTAssertFalse(configuration.assign(PlayerShortcut.quit.defaultBinding, to: .playPause))
        XCTAssertFalse(configuration.assign(ShortcutBinding(key: "h", modifiers: [.command]), to: .playPause))
        XCTAssertFalse(configuration.assign(ShortcutBinding(key: "a", modifiers: []), to: .playPause))
        XCTAssertFalse(configuration.assign(ShortcutBinding(key: "", modifiers: [.command]), to: .playPause))
        XCTAssertEqual(configuration, ShortcutConfiguration())
        XCTAssertTrue(configuration.assign(ShortcutBinding(key: "p", modifiers: [.command]), to: .playPause))
        XCTAssertFalse(configuration.assign(ShortcutBinding(key: "P", modifiers: [.command]), to: .next))
        XCTAssertTrue(configuration.assign(PlayerShortcut.playPause.defaultBinding, to: .playPause))
        XCTAssertEqual(configuration, ShortcutConfiguration())
    }
    func testLongTimeFormatting() {
        XCTAssertEqual(Queue.time(3600 * 3_000_000_000.0), "3000000000:00:00")
        XCTAssertEqual(Queue.time(-1), "0:00")
        XCTAssertEqual(Queue.time(.nan), "0:00")
    }
    func testWaveAnimation() {
        XCTAssertEqual(WaveAnimation.baseHeights, [6, 11, 18, 11, 6])
        for (index, base) in WaveAnimation.baseHeights.enumerated() {
            XCTAssertEqual(WaveAnimation.height(at: index, time: nil), base)
            XCTAssertEqual(WaveAnimation.height(at: index, time: .infinity), base)
            for sample in 0..<60 {
                let height = WaveAnimation.height(at: index, time: Double(sample) / 15.0)
                XCTAssertGreaterThanOrEqual(height, base * 0.35 - 1e-9)
                XCTAssertLessThanOrEqual(height, base + 1e-9)
            }
        }
        XCTAssertNotEqual(WaveAnimation.height(at: 2, time: 0), WaveAnimation.height(at: 2, time: 0.1))
        XCTAssertEqual(WaveAnimation.height(at: -1, time: 0), 0)
    }
    func testCloseBehaviorDefaultsAndPersistence() throws {
        XCTAssertEqual(CloseBehavior.defaultBehavior, .ask)
        XCTAssertEqual(CloseBehavior.restored(nil), .ask)
        XCTAssertEqual(CloseBehavior.restored("invalid"), .ask)
        XCTAssertEqual(CloseBehavior.allCases.count, 3)
        for behavior in CloseBehavior.allCases {
            XCTAssertEqual(CloseBehavior.restored(behavior.rawValue), behavior)
            XCTAssertFalse(behavior.title.isEmpty)
            XCTAssertFalse(behavior.detail.isEmpty)
            let encoded = try JSONEncoder().encode(behavior)
            XCTAssertEqual(try JSONDecoder().decode(CloseBehavior.self, from: encoded), behavior)
        }
    }
    func testThemes() { XCTAssertEqual(Theme.allCases.count, 6); XCTAssertEqual(Theme.graphite.rgb, 0xADB5C1) }
}
