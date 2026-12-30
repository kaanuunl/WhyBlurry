import CoreGraphics
import IOKit
import WhyBlurryCore

/// Asks the display hardware what it is sending right now. macOS keeps its own idea of the signal,
/// which is wrong after another app has switched the monitor.
enum Framebuffer {
    private typealias Open = @convention(c) (io_service_t, mach_port_t, UInt32, UnsafeMutablePointer<OpaquePointer?>) -> kern_return_t
    private typealias Get = @convention(c) (OpaquePointer, UnsafeMutablePointer<UInt32>, UnsafeMutablePointer<UInt32>) -> kern_return_t

    private static let library = dlopen("/System/Library/PrivateFrameworks/IOMobileFramebuffer.framework/IOMobileFramebuffer", RTLD_NOW)
    private static let open = dlsym(library, "IOMobileFramebufferOpen").map { unsafeBitCast($0, to: Open.self) }
    private static let get = dlsym(library, "IOMobileFramebufferGetDigitalOutMode").map { unsafeBitCast($0, to: Get.self) }

    static func link(_ display: CGDirectDisplayID) -> Link? {
        guard let open, let get else { return nil }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOMobileFramebufferShim"), &iterator)
                == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var services: [io_service_t] = []
        while case let service = IOIteratorNext(iterator), service != 0 { services.append(service) }
        defer { services.forEach { IOObjectRelease($0) } }
        // Identical monitors without a serial number cannot be told apart.
        let matching = services.filter { isFramebuffer($0, of: display) }
        guard matching.count == 1, let service = matching.first else { return nil }

        var connection: OpaquePointer?
        guard open(service, mach_task_self_, 0, &connection) == KERN_SUCCESS, let connection else { return nil }
        defer { Unmanaged<AnyObject>.fromOpaque(UnsafeRawPointer(connection)).release() }
        var color: UInt32 = 0, timing: UInt32 = 0
        guard get(connection, &color, &timing) == KERN_SUCCESS,
              let timings = property("TimingElements", of: service) as? [[String: Any]],
              let modes = timings.first(where: { $0["ID"] as? UInt32 == timing })?["ColorModes"] as? [[String: Any]],
              let element = modes.first(where: { $0["ID"] as? UInt32 == color }) else { return nil }
        return Link(hardware: element)
    }

    private static func isFramebuffer(_ service: io_service_t, of display: CGDirectDisplayID) -> Bool {
        guard let attributes = property("DisplayAttributes", of: service) as? [String: Any],
              let product = attributes["ProductAttributes"] as? [String: Any] else { return false }
        return product["LegacyManufacturerID"] as? UInt32 == CGDisplayVendorNumber(display)
            && product["ProductID"] as? UInt32 == CGDisplayModelNumber(display)
            && (product["SerialNumber"] as? UInt32 ?? 0) == CGDisplaySerialNumber(display)
    }

    private static func property(_ key: String, of service: io_service_t) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }
}
