import Foundation

/// How the color of each pixel is packed into the signal.
public enum Encoding: Int, Codable, Sendable {
    case rgb = 0, ycbcr444, ycbcr422, ycbcr420

    /// 4:2:2 and 4:2:0 share color between neighboring pixels, which smears the edges of text.
    public var sharesColor: Bool { self == .ycbcr422 || self == .ycbcr420 }

    public var name: String {
        switch self {
        case .rgb: "RGB"
        case .ycbcr444: "YCbCr 4:4:4"
        case .ycbcr422: "YCbCr 4:2:2"
        case .ycbcr420: "YCbCr 4:2:0"
        }
    }
}

/// What the Mac sends through the cable.
public struct Link: Hashable, Codable, Sendable {
    public var bits: Int
    public var fullRange: Bool
    /// The transfer function number macOS uses. 0 is SDR, anything else is HDR.
    public var eotf: Int
    public var encoding: Encoding

    public init(bits: Int, fullRange: Bool, eotf: Int = 0, encoding: Encoding) {
        self.bits = bits
        self.fullRange = fullRange
        self.eotf = eotf
        self.encoding = encoding
    }

    public var isHDR: Bool { eotf != 0 }

    public var summary: String {
        var parts = [encoding.name, "\(bits)-bit", fullRange ? "full range" : "limited range"]
        if isHDR { parts.append("HDR") }
        return parts.joined(separator: " · ")
    }
}

/// A resolution and refresh rate that macOS offers for a monitor.
public struct Mode: Hashable, Sendable {
    public var id: Int32
    /// Size of the desktop in points, the number shown in System Settings.
    public var width: Int, height: Int
    /// Size of the picture macOS draws.
    public var pixelWidth: Int, pixelHeight: Int
    public var hz: Double
    /// The picture is exactly as large as the panel.
    public var isNative: Bool

    public init(id: Int32, width: Int, height: Int, pixelWidth: Int, pixelHeight: Int, hz: Double, isNative: Bool = false) {
        self.id = id
        self.width = width
        self.height = height
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.hz = hz
        self.isNative = isNative
    }

    public var isHiDPI: Bool { pixelWidth > width }
    var roundedHz: Int { Int(hz.rounded()) }

    func hasSameSize(as other: Mode) -> Bool {
        width == other.width && height == other.height
            && pixelWidth == other.pixelWidth && pixelHeight == other.pixelHeight
    }

    public var summary: String {
        "\(width) × \(height)\(isHiDPI ? " HiDPI" : "") · \(roundedHz) Hz"
    }
}

/// The DisplayPort connection between the Mac and the monitor.
public struct Cable: Hashable, Sendable {
    public var port: String
    public var rate: String
    public var lanes: Int
    public var maxLanes: Int

    public init(port: String, rate: String, lanes: Int, maxLanes: Int) {
        self.port = port
        self.rate = rate
        self.lanes = lanes
        self.maxLanes = maxLanes
    }

    public var summary: String { "\(port) · \(rate) · \(lanes) lane\(lanes == 1 ? "" : "s")" }
}

public struct Display: Identifiable, Sendable {
    public var id: UInt32
    public var uuid: String
    public var name: String
    public var mode: Mode
    public var modes: [Mode]
    /// What can be sent in each mode, by mode id.
    public var links: [Int32: [Link]]
    /// What is going out right now.
    public var link: Link?
    /// What macOS goes back to when the monitor wakes up or changes its resolution.
    public var preferred: Link?
    public var cable: Cable?
    /// Width of the panel in millimetres, 0 when the monitor does not say.
    public var widthMM: Double

    public init(id: UInt32, uuid: String, name: String, mode: Mode, modes: [Mode], links: [Int32: [Link]] = [:],
                link: Link? = nil, preferred: Link? = nil, cable: Cable? = nil, widthMM: Double = 0) {
        self.id = id
        self.uuid = uuid
        self.name = name
        self.mode = mode
        self.modes = modes
        self.links = links
        self.link = link
        self.preferred = preferred
        self.cable = cable
        self.widthMM = widthMM
    }

    /// The panel's own resolution, turned the way the monitor is turned.
    var native: (width: Int, height: Int)? {
        modes.filter(\.isNative).max { $0.pixelWidth * $0.pixelHeight < $1.pixelWidth * $1.pixelHeight }
            .map { ($0.pixelWidth, $0.pixelHeight) }
    }

    var pixelsPerInch: Double? {
        guard let native, widthMM > 0 else { return nil }
        return Double(native.width) / (widthMM / 25.4)
    }
}
