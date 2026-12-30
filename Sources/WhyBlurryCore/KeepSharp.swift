import Foundation

/// Decides when to put a monitor back after macOS changed its signal by itself.
public struct KeepSharp {
    /// The signal the user chose, by monitor.
    public var chosen: [String: Link]
    private var attempts: [String: [Date]] = [:]

    /// Something else may be switching the same monitor. Stop after a few tries instead of fighting it.
    static let limit = 3
    static let window: TimeInterval = 300

    public init(chosen: [String: Link] = [:]) { self.chosen = chosen }

    /// The signal to switch to, or nil when the monitor is fine or should be left alone. Counts as an attempt.
    public mutating func correction(for display: Display, now: Date = Date()) -> Link? {
        guard let target = target(for: display) else { return nil }
        let recent = attempts[display.uuid, default: []].filter { now.timeIntervalSince($0) < Self.window }
        guard recent.count < Self.limit else { return nil }
        attempts[display.uuid] = recent + [now]
        return target
    }

    private func target(for display: Display) -> Link? {
        guard let link = display.link else { return nil }
        if let wanted = chosen[display.uuid], wanted.isHDR == link.isHDR,
           display.links[display.mode.id, default: []].contains(wanted) {
            return wanted == link && (display.preferred ?? link) == link ? nil : wanted
        }
        guard let fix = diagnose(display).first(where: { $0.kind == .sharedColor || $0.kind == .temporary })?.fix, fix.modeID == nil else { return nil }
        return fix.link
    }
}
