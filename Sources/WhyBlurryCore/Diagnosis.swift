/// A change that would make the picture better.
public struct Fix: Hashable, Sendable {
    public var label: String
    public var modeID: Int32?
    public var link: Link?
}

public struct Finding: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case sharedColor, temporary, ycbcr, limitedRange, colorDepth
        case belowNative, shrunk, standardText, lowDensity, refreshRate, cable
    }

    public enum Severity: Int, Sendable {
        /// Makes text soft.
        case blurry
        /// Does not blur anything, but the picture could be better.
        case tip
        /// Worth knowing. There is nothing to change.
        case info
    }

    public var kind: Kind
    public var severity: Severity
    public var title: String
    public var detail: String
    public var fix: Fix?
    public var id: Kind { kind }
}

/// Everything worth saying about a monitor, worst first.
public func diagnose(_ display: Display) -> [Finding] {
    let found = [color(display), size(display), refreshRate(display), density(display), cable(display)].compactMap { $0 }
    return Finding.Severity.allCases.flatMap { severity in found.filter { $0.severity == severity } }
}

extension Finding.Severity: CaseIterable {}

// MARK: - Color

extension Display {
    /// The best uncompressed signal in a mode, without turning HDR on or off.
    func bestRGB(in mode: Mode) -> Link? {
        best(links[mode.id, default: []].filter { $0.encoding == .rgb })
    }

    private func best(_ links: [Link]) -> Link? {
        links.filter { $0.isHDR == (link?.isHDR ?? false) }
            .max { ($0.fullRange ? 1 : 0, $0.bits) < ($1.fullRange ? 1 : 0, $1.bits) }
    }

    fileprivate var best444: Link? { best(links[mode.id, default: []].filter { $0.encoding == .ycbcr444 }) }

    /// The same picture at a lower refresh rate, fastest first.
    fileprivate var slowerModes: [Mode] {
        modes.filter { $0.hasSameSize(as: mode) && $0.hz < mode.hz - 0.5 }.sorted { $0.hz > $1.hz }
    }

    fileprivate var connection: String { cable.map { "This connection (\($0.summary))" } ?? "This connection" }
}

private func color(_ display: Display) -> Finding? {
    guard let link = display.link else { return nil }
    let rgb = display.bestRGB(in: display.mode)

    if link.encoding.sharesColor {
        let title = "Color is compressed (\(link.encoding.name))"
        let why = "Neighboring pixels share one color, so the edges of text look soft or fringed."
        func finding(_ detail: String, _ fix: Fix?) -> Finding {
            Finding(kind: .sharedColor, severity: .blurry, title: title, detail: detail, fix: fix)
        }
        if let rgb { return finding(why, Fix(label: "Use RGB", link: rgb)) }
        if let full = display.best444 { return finding(why, Fix(label: "Use 4:4:4", link: full)) }
        for slower in display.slowerModes {
            guard let rgb = display.bestRGB(in: slower) else { continue }
            return finding("\(why) \(display.connection) has no room for full color at \(display.mode.roundedHz) Hz.",
                           Fix(label: "Use \(slower.roundedHz) Hz", modeID: slower.id, link: rgb))
        }
        return finding(link.isHDR
            ? "\(why) macOS offers nothing better while HDR is on. Turn HDR off in System Settings for sharper text."
            : "\(why) macOS offers nothing better on this connection. Try another cable, port or adapter.", nil)
    }
    if let preferred = display.preferred, preferred.encoding.sharesColor, preferred.isHDR == link.isHDR {
        return Finding(kind: .temporary, severity: .tip, title: "This will not last",
                       detail: "Another app switched this monitor to \(link.encoding.name). macOS still prefers \(preferred.encoding.name) and "
                           + "goes back to it after sleep, or when a game changes the resolution.",
                       fix: Fix(label: "Make it stick", link: link))
    }
    if link.encoding == .ycbcr444 {
        return Finding(kind: .ycbcr, severity: .tip, title: "Color goes out as YCbCr",
                       detail: "Text stays sharp, but some monitors show slightly wrong colors this way.",
                       fix: rgb.map { Fix(label: "Use RGB", link: $0) })
    }
    if !link.fullRange, let rgb, rgb.fullRange {
        return Finding(kind: .limitedRange, severity: .tip, title: "Limited color range",
                       detail: "Most monitors show this as gray blacks and washed out colors. Some TVs expect it.",
                       fix: Fix(label: "Use full range", link: rgb))
    }
    if let rgb, rgb.bits > link.bits, rgb.fullRange || !link.fullRange {
        return Finding(kind: .colorDepth, severity: .tip, title: "\(rgb.bits)-bit color is available",
                       detail: "Smoother gradients. Text looks the same.",
                       fix: Fix(label: "Use \(rgb.bits)-bit", link: rgb))
    }
    return nil
}

private func cable(_ display: Display) -> Finding? {
    guard let link = display.link, link.encoding == .rgb, let here = display.bestRGB(in: display.mode), here.bits < 10,
          let slower = display.slowerModes.first(where: { (display.bestRGB(in: $0)?.bits ?? 0) >= 10 }) else { return nil }
    return Finding(kind: .cable, severity: .info, title: "The connection is full",
                   detail: "\(display.connection) carries \(here.bits)-bit color at \(display.mode.roundedHz) Hz. "
                       + "10-bit color needs \(slower.roundedHz) Hz or less. Text looks the same either way.")
}

// MARK: - Size

private func size(_ display: Display) -> Finding? {
    guard let native = display.native else { return nil }
    let mode = display.mode

    if mode.pixelWidth < native.width || mode.pixelHeight < native.height {
        let better = display.modes
            .filter { $0.pixelWidth == native.width && $0.pixelHeight == native.height }
            .min { (abs($0.width - mode.width), abs($0.hz - mode.hz)) < (abs($1.width - mode.width), abs($1.hz - mode.hz)) }
        return Finding(kind: .belowNative, severity: .blurry, title: "The picture is stretched",
                       detail: "macOS sends \(mode.pixelWidth) × \(mode.pixelHeight) and the monitor stretches it to its "
                           + "\(native.width) × \(native.height) pixels.",
                       fix: better.map { Fix(label: "Use \($0.width) × \($0.height)", modeID: $0.id) })
    }
    if mode.pixelWidth % native.width != 0 || mode.pixelHeight % native.height != 0 {
        return Finding(kind: .shrunk, severity: .tip, title: "The picture is scaled",
                       detail: "macOS draws \(mode.pixelWidth) × \(mode.pixelHeight) and shrinks it to \(native.width) × \(native.height). "
                           + "Text is a little softer than at a size that divides evenly.")
    }
    return nil
}

private func density(_ display: Display) -> Finding? {
    guard let native = display.native, !display.mode.isHiDPI, display.mode.pixelWidth == native.width else { return nil }
    let mode = display.mode
    let smooth = display.modes.filter { $0.isHiDPI && $0.width == mode.width && $0.height == mode.height && $0.hz >= mode.hz - 0.5 }
        .min { $0.hz < $1.hz }
    if let smooth {
        return Finding(kind: .standardText, severity: .tip, title: "Smoother text is available",
                       detail: "macOS can draw everything at twice the size and shrink it. Same desktop size, smoother letters.",
                       fix: Fix(label: "Use HiDPI", modeID: smooth.id))
    }
    guard let density = display.pixelsPerInch, density < 110 else { return nil }
    return Finding(kind: .lowDensity, severity: .info, title: "The pixels are large",
                   detail: "About \(Int(density)) pixels per inch. A MacBook has more than 200, so text looks coarser here. "
                       + "That is the panel, no setting changes it.")
}

// MARK: - Speed

private func refreshRate(_ display: Display) -> Finding? {
    let faster = display.modes
        .filter { $0.hasSameSize(as: display.mode) && $0.hz > display.mode.hz + 1 && display.bestRGB(in: $0) != nil }
        .max { $0.hz < $1.hz }
    guard let faster else { return nil }
    return Finding(kind: .refreshRate, severity: .tip, title: "\(faster.roundedHz) Hz is available",
                   detail: "The monitor runs at \(display.mode.roundedHz) Hz. Faster means smoother scrolling and movement.",
                   fix: Fix(label: "Use \(faster.roundedHz) Hz", modeID: faster.id, link: display.bestRGB(in: faster)))
}
