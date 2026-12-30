import XCTest
@testable import WhyBlurryCore

final class ColorProfilesTests: XCTestCase {
    private let mine = URL(fileURLWithPath: "/Library/ColorSync/Profiles/mine.icc")

    private func info(signal: Any, custom: [String: Any]?) -> [String: Any] {
        var info: [String: Any] = ["FactoryProfiles": ["\(signal)": ["DeviceModeDescription": "Test"], "DeviceDefaultProfileID": signal]]
        info["CustomProfiles"] = custom
        return info
    }

    func testFindsTheProfileOfThisSignal() {
        XCTAssertEqual(pickedProfile(info(signal: "HDMI HD", custom: ["HDMI HD": mine])), mine)
        XCTAssertEqual(pickedProfile(info(signal: 1, custom: ["1": mine.absoluteString])), mine)
    }

    func testIgnoresTheProfileOfAnotherSignal() {
        XCTAssertNil(pickedProfile(info(signal: "1", custom: ["HDMI HD": mine])))
        XCTAssertNil(pickedProfile(info(signal: "1", custom: nil)))
        XCTAssertNil(pickedProfile([:]))
    }
}
