import XCTest
@testable import WhyBlurryCore

private let rgb8 = Link(bits: 8, fullRange: true, encoding: .rgb)
private let rgb8Limited = Link(bits: 8, fullRange: false, encoding: .rgb)
private let rgb10 = Link(bits: 10, fullRange: true, encoding: .rgb)
private let ycc444 = Link(bits: 8, fullRange: false, encoding: .ycbcr444)
private let ycc422 = Link(bits: 10, fullRange: false, encoding: .ycbcr422)
private let hdr422 = Link(bits: 10, fullRange: false, eotf: 2, encoding: .ycbcr422)
private let hdrRGB = Link(bits: 10, fullRange: true, eotf: 2, encoding: .rgb)

private func mode(_ id: Int32, _ width: Int, _ height: Int, scale: Double = 1, hz: Double = 60, native: Bool = false) -> Mode {
    Mode(id: id, width: width, height: height, pixelWidth: Int(Double(width) * scale), pixelHeight: Int(Double(height) * scale),
         hz: hz, isNative: native)
}

private func display(_ mode: Mode, others: [Mode] = [], links: [Int32: [Link]] = [:], link: Link? = rgb8,
                     cable: Cable? = nil, widthMM: Double = 0) -> Display {
    Display(id: 1, uuid: "A", name: "Test", mode: mode, modes: [mode] + others, links: links, link: link, cable: cable, widthMM: widthMM)
}

final class DiagnosisTests: XCTestCase {
    private let fullHD = mode(1, 1920, 1080, native: true)

    private func finding(_ kind: Finding.Kind, _ display: Display) -> Finding? { diagnose(display).first { $0.kind == kind } }

    func testNativeRGBIsSharp() {
        XCTAssertEqual(diagnose(display(fullHD, links: [1: [rgb8, ycc422]])), [])
    }

    // MARK: Color

    func testSharedColorOffersTheDeepestRGB() {
        let found = finding(.sharedColor, display(fullHD, links: [1: [ycc422, rgb8, rgb10]], link: ycc422))
        XCTAssertEqual(found?.severity, .blurry)
        XCTAssertEqual(found?.fix?.link, rgb10)
        XCTAssertNil(found?.fix?.modeID)
    }

    func testNoticesRGBThatWillNotLast() {
        var forced = display(fullHD, links: [1: [ycc422, rgb8]], link: rgb8)
        forced.preferred = ycc422
        let found = finding(.temporary, forced)
        XCTAssertEqual(found?.severity, .tip)
        XCTAssertEqual(found?.fix?.link, rgb8)
        XCTAssertTrue(forced.isSharp, "it is sharp right now")

        forced.preferred = rgb8
        XCTAssertNil(finding(.temporary, forced))
        forced.preferred = nil
        XCTAssertNil(finding(.temporary, forced))
    }

    func testFullRangeBeatsDepth() {
        let deepLimited = Link(bits: 10, fullRange: false, encoding: .rgb)
        let found = finding(.sharedColor, display(fullHD, links: [1: [ycc422, deepLimited, rgb8]], link: ycc422))
        XCTAssertEqual(found?.fix?.link, rgb8)
    }

    func testSharedColorFallsBackTo444() {
        let found = finding(.sharedColor, display(fullHD, links: [1: [ycc422, ycc444]], link: ycc422))
        XCTAssertEqual(found?.fix?.link, ycc444)
    }

    func testSharedColorLowersTheRefreshRateWhenTheCableIsFull() {
        let fast = mode(1, 3840, 2160, hz: 144, native: true)
        let slower = mode(2, 3840, 2160, hz: 120, native: true), slowest = mode(3, 3840, 2160, native: true)
        let found = finding(.sharedColor, display(fast, others: [slowest, slower],
                                                   links: [1: [ycc422], 2: [ycc422, rgb8], 3: [rgb10]], link: ycc422))
        XCTAssertEqual(found?.fix?.modeID, 2)
        XCTAssertEqual(found?.fix?.link, rgb8)
        XCTAssertEqual(found?.fix?.label, "Use 120 Hz")
    }

    func testHDRStaysOnWhenItCan() {
        let found = finding(.sharedColor, display(fullHD, links: [1: [hdr422, hdrRGB, rgb10]], link: hdr422))
        XCTAssertEqual(found?.fix?.link, hdrRGB)
    }

    func testHDRIsNeverTurnedOffByAFix() {
        let found = finding(.sharedColor, display(fullHD, links: [1: [hdr422, rgb10]], link: hdr422))
        XCTAssertNotNil(found)
        XCTAssertNil(found?.fix)
        XCTAssertTrue(found!.detail.contains("HDR"))
    }

    func testYCbCr444IsOnlyATip() {
        let found = finding(.ycbcr, display(fullHD, links: [1: [ycc444, rgb8]], link: ycc444))
        XCTAssertEqual(found?.severity, .tip)
        XCTAssertEqual(found?.fix?.link, rgb8)
    }

    func testLimitedRange() {
        let found = finding(.limitedRange, display(fullHD, links: [1: [rgb8Limited, rgb8]], link: rgb8Limited))
        XCTAssertEqual(found?.severity, .tip)
        XCTAssertEqual(found?.fix?.link, rgb8)
        XCTAssertNil(finding(.limitedRange, display(fullHD, links: [1: [rgb8Limited]], link: rgb8Limited)))
    }

    func testColorDepth() {
        XCTAssertEqual(finding(.colorDepth, display(fullHD, links: [1: [rgb8, rgb10]]))?.fix?.link, rgb10)
    }

    func testCableThatIsTooSlowForTenBit() {
        let fast = mode(1, 1920, 1080, hz: 300, native: true), slower = mode(2, 1920, 1080, hz: 240, native: true)
        let cable = Cable(port: "USB-C", rate: "5.4 Gbps (HBR2)", lanes: 4, maxLanes: 4)
        let found = finding(.cable, display(fast, others: [slower], links: [1: [rgb8], 2: [rgb8, rgb10]], cable: cable))
        XCTAssertEqual(found?.severity, .info)
        XCTAssertNil(found?.fix)
        XCTAssertTrue(found!.detail.contains("240 Hz"))
        XCTAssertTrue(found!.detail.contains("HBR2"))
    }

    func testUnknownLinkSaysNothingAboutColor() {
        XCTAssertEqual(diagnose(display(fullHD, link: nil)), [])
    }

    // MARK: Size

    func testBelowNativePicksTheNativeModeClosestInSize() {
        let current = mode(1, 1600, 900, hz: 60)
        let tiny = mode(2, 3840, 2160, native: true), retina = mode(3, 1920, 1080, scale: 2, native: true)
        let slow = mode(4, 1920, 1080, scale: 2, hz: 30, native: true)
        let found = finding(.belowNative, display(current, others: [tiny, slow, retina]))
        XCTAssertEqual(found?.severity, .blurry)
        XCTAssertEqual(found?.fix?.modeID, 3)
    }

    func testRotatedMonitorIsComparedTheRightWayRound() {
        XCTAssertEqual(diagnose(display(mode(1, 1080, 1920, native: true))), [])
    }

    func testWholeNumberShrinkingIsSharp() {
        let current = mode(1, 1920, 1080, scale: 2)
        XCTAssertEqual(diagnose(display(current, others: [mode(2, 1920, 1080, native: true)])), [])
    }

    func testUnevenShrinkingIsATip() {
        let current = mode(1, 2560, 1440, scale: 2)
        let found = finding(.shrunk, display(current, others: [mode(2, 3840, 2160, native: true)]))
        XCTAssertEqual(found?.severity, .tip)
        XCTAssertNil(found?.fix)
    }

    func testSmoothTextIsOfferedAtTheSameSizeAndSpeed() {
        let current = mode(1, 2560, 1440, hz: 120, native: true)
        let slowSmooth = mode(2, 2560, 1440, scale: 2, hz: 60), smooth = mode(3, 2560, 1440, scale: 2, hz: 120)
        let found = finding(.standardText, display(current, others: [slowSmooth, smooth]))
        XCTAssertEqual(found?.fix?.modeID, 3)
        XCTAssertNil(finding(.standardText, display(current, others: [slowSmooth])), "smooth text must not cost refresh rate")
    }

    func testLowDensityIsExplained() {
        let found = finding(.lowDensity, display(fullHD, widthMM: 602))
        XCTAssertEqual(found?.severity, .info)
        XCTAssertTrue(found!.detail.contains("81"), found!.detail)
        XCTAssertNil(finding(.lowDensity, display(mode(1, 1920, 1080, scale: 2, native: true), widthMM: 602)))
    }

    // MARK: Speed

    func testFasterRefreshRate() {
        let faster = mode(2, 1920, 1080, hz: 144, native: true), fastest = mode(3, 1920, 1080, hz: 240, native: true)
        let found = finding(.refreshRate, display(fullHD, others: [faster, fastest], links: [1: [rgb8], 2: [rgb8], 3: [ycc422]]))
        XCTAssertEqual(found?.fix?.modeID, 2, "240 Hz would bring compressed color back")
        XCTAssertEqual(found?.fix?.link, rgb8)
    }

    func testAlmostEqualRefreshRatesAreTheSame() {
        let ntsc = mode(1, 1920, 1080, hz: 59.94, native: true)
        XCTAssertNil(finding(.refreshRate, display(ntsc, others: [fullHD], links: [1: [rgb8]])))
    }

    func testWorstFindingComesFirst() {
        let faster = mode(2, 1920, 1080, hz: 144, native: true)
        let found = diagnose(display(fullHD, others: [faster], links: [1: [ycc422, rgb8], 2: [rgb8]], link: ycc422,
                                     widthMM: 602))
        XCTAssertEqual(found.map(\.kind), [.sharedColor, .refreshRate, .lowDensity])
    }
}
