extension Display {
    public var isSharp: Bool { !diagnose(self).contains { $0.severity == .blurry } }
    public var verdict: String { isSharp ? "Sharp" : "Could be sharper" }
}

/// Plain text for a bug report. Leaves out serial numbers and other ids.
public func report(_ displays: [Display], system: String) -> String {
    var lines = ["WhyBlurry report", system]
    if displays.isEmpty { lines += ["", "No external monitor found."] }
    for display in displays {
        lines += ["", "\(display.name): \(display.verdict)",
                  "  Mode:   \(display.mode.summary), draws \(display.mode.pixelWidth) × \(display.mode.pixelHeight)",
                  "  Signal: \(display.link?.summary ?? "unknown")"]
        if let cable = display.cable { lines.append("  Cable:  \(cable.summary)") }
        for finding in diagnose(display) {
            lines.append("  - \(finding.title). \(finding.detail)" + (finding.fix.map { " [\($0.label)]" } ?? ""))
        }
        let offered = display.links[display.mode.id, default: []].map(\.summary)
        if !offered.isEmpty { lines.append("  Offered here: " + offered.joined(separator: " | ")) }
    }
    return lines.joined(separator: "\n")
}
