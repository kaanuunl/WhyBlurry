import AppKit
import WhyBlurryCore

/// Switching a monitor makes it go black for a moment and can freeze a game,
/// so nothing is switched by itself while one is running or an app is full screen.
enum Busy {
    static var isNow: Bool { isGameRunning || isFullScreenInFront }

    /// Also true when the game is in the background, because it still notices.
    static var isGameRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { app in
            app.activationPolicy == .regular && app.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary }.map(isGame) == true
        }
    }

    static var isFullScreenInFront: Bool {
        guard let app = NSWorkspace.shared.frontmostApplication, app.bundleIdentifier != "com.apple.finder",
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let screens = NSScreen.screens.compactMap(\.displayID).map(CGDisplayBounds)
        return windows.contains { window in
            guard window[kCGWindowOwnerPID as String] as? pid_t == app.processIdentifier,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return false }
            return screens.contains { frame.contains($0) }
        }
    }
}
