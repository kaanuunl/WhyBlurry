import XCTest
@testable import WhyBlurryCore

final class KeepSharpTests: XCTestCase {
    private let rgb8 = Link(bits: 8, fullRange: true, encoding: .rgb)
    private let rgb10 = Link(bits: 10, fullRange: true, encoding: .rgb)
    private let ycc = Link(bits: 10, fullRange: false, encoding: .ycbcr422)
    private let hdr = Link(bits: 10, fullRange: false, eotf: 2, encoding: .ycbcr422)

    private func display(_ link: Link?, offers: [Link]) -> Display {
        let mode = Mode(id: 1, width: 1920, height: 1080, pixelWidth: 1920, pixelHeight: 1080, hz: 60, isNative: true)
        return Display(id: 1, uuid: "SECRET-ID", name: "Test", mode: mode, modes: [mode], links: [1: offers], link: link)
    }

    func testLeavesASharpMonitorAlone() {
        var keep = KeepSharp()
        XCTAssertNil(keep.correction(for: display(rgb8, offers: [rgb8, rgb10])))
        XCTAssertNil(keep.correction(for: display(nil, offers: [])))
    }

    func testGoesBackToRGB() {
        var keep = KeepSharp()
        XCTAssertEqual(keep.correction(for: display(ycc, offers: [ycc, rgb8])), rgb8)
    }

    func testPrefersWhatTheUserChose() {
        var keep = KeepSharp(chosen: ["SECRET-ID": rgb8])
        XCTAssertEqual(keep.correction(for: display(rgb10, offers: [rgb8, rgb10])), rgb8)
        XCTAssertEqual(keep.correction(for: display(ycc, offers: [ycc, rgb10])), rgb10, "the choice is not offered in this mode")
    }

    func testChosenCompressedColorIsRespected() {
        var keep = KeepSharp(chosen: ["SECRET-ID": ycc])
        XCTAssertNil(keep.correction(for: display(ycc, offers: [ycc, rgb8])))
    }

    func testDoesNotLeaveHDR() {
        var keep = KeepSharp(chosen: ["SECRET-ID": rgb8])
        XCTAssertNil(keep.correction(for: display(hdr, offers: [hdr, rgb8])))
    }

    func testStopsFightingAndTriesAgainLater() {
        var keep = KeepSharp()
        let blurry = display(ycc, offers: [ycc, rgb8]), start = Date()
        for second in 0..<3 { XCTAssertNotNil(keep.correction(for: blurry, now: start.addingTimeInterval(Double(second)))) }
        XCTAssertNil(keep.correction(for: blurry, now: start.addingTimeInterval(10)))
        XCTAssertNotNil(keep.correction(for: blurry, now: start.addingTimeInterval(310)))
    }

    func testMakesForcedRGBLast() {
        var keep = KeepSharp(), forced = display(rgb8, offers: [ycc, rgb8])
        forced.preferred = ycc
        XCTAssertEqual(keep.correction(for: forced), rgb8)
        forced.preferred = rgb8
        XCTAssertNil(keep.correction(for: forced))
    }

    func testKnowsGames() {
        XCTAssertTrue(isGame(["LSApplicationCategoryType": "public.app-category.games"]))
        XCTAssertTrue(isGame(["LSApplicationCategoryType": "public.app-category.action-games"]))
        XCTAssertTrue(isGame(["LSSupportsGameMode": true]))
        XCTAssertTrue(isGame(["GCSupportsGameMode": true]))
        XCTAssertFalse(isGame(["LSApplicationCategoryType": "public.app-category.games", "GCSupportsGameMode": false, "LSUIElement": true]))
        XCTAssertFalse(isGame(["LSApplicationCategoryType": "public.app-category.productivity"]))
        XCTAssertFalse(isGame([:]))
    }

    func testReportHasNoIds() {
        let text = report([display(ycc, offers: [ycc, rgb8])], system: "macOS 15")
        XCTAssertTrue(text.contains("Could be sharper"))
        XCTAssertTrue(text.contains("[Use RGB]"))
        XCTAssertFalse(text.contains("SECRET-ID"))
        XCTAssertTrue(report([], system: "macOS 15").contains("No external monitor"))
    }
}
