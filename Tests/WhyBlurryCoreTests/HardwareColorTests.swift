import XCTest
@testable import WhyBlurryCore

/// The elements are from a Samsung Odyssey G40H and were compared with what macOS lists for the same mode.
final class HardwareColorTests: XCTestCase {
    private func link(_ depth: Int, _ range: Int, _ eotf: Int, _ encoding: Int) -> Link? {
        Link(hardware: ["Depth": depth, "DynamicRange": range, "EOTF": eotf, "PixelEncoding": encoding])
    }

    func testKnownElements() {
        XCTAssertEqual(link(8, 0, 0, 0), Link(bits: 8, fullRange: true, encoding: .rgb))
        XCTAssertEqual(link(8, 1, 0, 3), Link(bits: 8, fullRange: false, encoding: .ycbcr444))
        XCTAssertEqual(link(10, 1, 0, 2), Link(bits: 10, fullRange: false, encoding: .ycbcr422))
        XCTAssertEqual(link(10, 1, 2, 2), Link(bits: 10, fullRange: false, eotf: 2, encoding: .ycbcr422))
    }

    func testUnknownElements() {
        XCTAssertNil(link(12, 1, 2, 6), "Dolby Vision")
        XCTAssertNil(Link(hardware: [:]))
    }
}
