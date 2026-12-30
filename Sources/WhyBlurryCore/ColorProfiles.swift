import Foundation

/// The color profile the user picked, or nil when the monitor uses its own.
///
/// macOS remembers a profile for each kind of signal, so a profile picked while the monitor got YCbCr
/// is not used for RGB. `info` is what ColorSync says about the monitor.
public func pickedProfile(_ info: [String: Any]) -> URL? {
    guard let factory = info["FactoryProfiles"] as? [String: Any], let signal = factory["DeviceDefaultProfileID"],
          let picked = (info["CustomProfiles"] as? [String: Any])?["\(signal)"] else { return nil }
    return picked as? URL ?? (picked as? String).flatMap(URL.init(string:))
}
