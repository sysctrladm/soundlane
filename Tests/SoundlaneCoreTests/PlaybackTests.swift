import XCTest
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
    func testThemes() { XCTAssertEqual(Theme.allCases.count, 6); XCTAssertEqual(Theme.graphite.rgb, 0xF5F5F5) }
}
