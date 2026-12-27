import XCTest
@testable import SoundlaneCore
final class ReleaseVersionTests: XCTestCase {
    func testNumericOrdering() {
        XCTAssertGreaterThan(ReleaseVersion("v1.0.20")!, ReleaseVersion("1.0.8")!)
        XCTAssertEqual(ReleaseVersion("v1.0.18"), ReleaseVersion("1.0.18"))
    }
    func testStableAndInvalid() {
        XCTAssertTrue(ReleaseVersion("1.0.18")!.isStable)
        XCTAssertFalse(ReleaseVersion("1.0.19")!.isStable)
        for tag in ["1.0", "1.0.20-beta", "1..20", "1.0.-2", "1.0.999999999999999999999"] { XCTAssertNil(ReleaseVersion(tag)) }
    }
}
