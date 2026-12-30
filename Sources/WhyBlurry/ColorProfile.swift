import ColorSync
import CoreGraphics
import Foundation
import WhyBlurryCore

enum ColorProfile {
    /// The profile the user picked for the signal the monitor gets now.
    static func picked(for display: CGDirectDisplayID) -> URL? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue() else { return nil }
        let info = ColorSyncDeviceCopyDeviceInfo(kColorSyncDisplayDeviceClass.takeUnretainedValue(), uuid)?.takeRetainedValue()
        return (info as? [String: Any]).flatMap(pickedProfile)
    }

    /// Uses a profile for the new signal too, unless the user picked another one for it.
    static func carryOver(_ profile: URL, to display: CGDirectDisplayID) async {
        // macOS needs a moment to notice the new signal.
        for _ in 0..<12 {
            if picked(for: display) == nil { return set(profile, for: display) }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    private static func set(_ profile: URL, for display: CGDirectDisplayID) {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue() else { return }
        let current = kColorSyncDeviceDefaultProfileID.takeUnretainedValue() as String
        ColorSyncDeviceSetCustomProfiles(kColorSyncDisplayDeviceClass.takeUnretainedValue(), uuid, [current: profile as CFURL] as CFDictionary)
    }
}
