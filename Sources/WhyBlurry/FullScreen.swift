import AppKit

/// Switching a monitor makes it go black for a moment, which is no fun in the middle of a game or a film.
enum FullScreen {
    static var isInFront: Bool {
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
