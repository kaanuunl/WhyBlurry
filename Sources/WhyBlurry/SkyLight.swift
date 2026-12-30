import CoreGraphics
import WhyBlurryCore

/// The part of macOS that knows how a picture is sent to a monitor. Apple does not document it,
/// so every function is looked up at run time and may be missing.
enum SkyLight {
    private typealias Count = @convention(c) (UInt32, Int32, UnsafeMutablePointer<Int32>) -> Int32
    private typealias List = @convention(c) (UInt32, Int32, UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>,
                                             UnsafeMutablePointer<Int32>) -> Int32
    // The last two arguments are one 16 byte struct: bits, range, transfer function, encoding.
    private typealias Set = @convention(c) (UInt32, UInt64, UInt64) -> Int32

    private static let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
    private static func find<T>(_ name: String, _ type: T.Type) -> T? {
        dlsym(library, name).map { unsafeBitCast($0, to: type) }
    }

    private static let count = find("SLSGetDisplayOutputModeCount", Count.self)
    private static let list = find("SLSGetDisplayOutputModeLinkDescriptions", List.self)
    private static let set = find("SLSSetDisplayOutputMode", Set.self)

    static var canSwitch: Bool { count != nil && list != nil && set != nil }

    /// What can be sent in a mode. `current` is only filled in for the mode the monitor is in.
    static func links(_ display: CGDirectDisplayID, mode: Int32) -> (offered: [Link], current: Link?) {
        var size: Int32 = 0
        guard let count, let list, count(display, mode, &size) == 0, (1...256).contains(size) else { return ([], nil) }
        var raw = [Int32](repeating: 0, count: Int(size) * 4)
        var filled = size, index: Int32 = -1
        guard raw.withUnsafeMutableBytes({ list(display, mode, $0.baseAddress!, &filled, &index) }) == 0,
              (1...size).contains(filled) else { return ([], nil) }
        let links = (0..<Int(filled)).map { row -> Link? in
            guard let encoding = Encoding(rawValue: Int(raw[row * 4 + 3])) else { return nil }
            return Link(bits: Int(raw[row * 4]), fullRange: raw[row * 4 + 1] == 1, eotf: Int(raw[row * 4 + 2]), encoding: encoding)
        }
        return (links.compactMap { $0 }, links.indices.contains(Int(index)) ? links[Int(index)] : nil)
    }

    static func set(_ link: Link, on display: CGDirectDisplayID) -> Bool {
        func pack(_ low: Int, _ high: Int) -> UInt64 { UInt64(UInt32(low)) | UInt64(UInt32(high)) << 32 }
        return set?(display, pack(link.bits, link.fullRange ? 1 : 0), pack(link.eotf, link.encoding.rawValue)) == 0
    }
}
