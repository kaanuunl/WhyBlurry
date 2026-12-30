import AppKit
import IOKit
import WhyBlurryCore

/// Reads the connected monitors and switches them.
enum Monitors {
    static func external() -> [Display] {
        let cables = Cables.connected()
        return online().filter { CGDisplayIsBuiltin($0) == 0 }.compactMap { read($0, cables: cables) }
    }

    private static func online() -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 32), count: UInt32 = 0
        guard CGGetOnlineDisplayList(32, &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    private static func read(_ id: CGDirectDisplayID, cables: [Cables.Connection]) -> Display? {
        guard let current = CGDisplayCopyDisplayMode(id) else { return nil }
        let mode = Mode(current)
        let modes = systemModes(id).map(Mode.init)
        var links: [Int32: [Link]] = [:]
        for mode in modes { links[mode.id] = SkyLight.links(id, mode: mode.id).offered }
        let now = SkyLight.links(id, mode: mode.id)
        links[mode.id] = now.offered

        // Virtual displays, such as AirPlay or Sidecar, have no signal to look at.
        let product = Int(CGDisplayModelNumber(id)), vendor = Int(CGDisplayVendorNumber(id))
        let name = NSScreen.screens.first { $0.displayID == id }?.localizedName ?? "Monitor \(vendor)-\(product)"
        let matching = cables.filter { $0.product == product && $0.name == name }
        return Display(id: id, uuid: uuid(id), name: name, mode: mode, modes: modes.contains(mode) ? modes : modes + [mode],
                       links: links, link: Framebuffer.link(id) ?? now.current, preferred: now.current,
                       // Two monitors of the same model look alike here, so name the cable only when there is no doubt.
                       cable: matching.count == 1 ? matching[0].cable : nil,
                       widthMM: CGDisplayScreenSize(id).width)
    }

    private static func systemModes(_ id: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let all = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] ?? []
        return all.filter { $0.isUsableForDesktopGUI() }
    }

    private static func uuid(_ id: CGDirectDisplayID) -> String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return "\(id)" }
        return CFUUIDCreateString(nil, uuid) as String
    }

    /// Switches a monitor and waits until macOS reports the new state.
    static func apply(modeID: Int32?, link: Link?, to id: CGDirectDisplayID) async -> Bool {
        let profile = ColorProfile.picked(for: id)
        let worked = await change(modeID: modeID, link: link, on: id)
        if let profile { Task { await ColorProfile.carryOver(profile, to: id) } }
        return worked
    }

    private static func change(modeID: Int32?, link: Link?, on id: CGDirectDisplayID) async -> Bool {
        if let modeID, CGDisplayCopyDisplayMode(id)?.ioDisplayModeID != modeID {
            guard let mode = systemModes(id).first(where: { $0.ioDisplayModeID == modeID }) else { return false }
            var configuration: CGDisplayConfigRef?
            guard CGBeginDisplayConfiguration(&configuration) == .success else { return false }
            guard CGConfigureDisplayWithDisplayMode(configuration, id, mode, nil) == .success else {
                CGCancelDisplayConfiguration(configuration)
                return false
            }
            guard CGCompleteDisplayConfiguration(configuration, .permanently) == .success,
                  await settled({ CGDisplayCopyDisplayMode(id)?.ioDisplayModeID == modeID }) else { return false }
        }
        guard let link else { return true }
        // Both have to agree. When only the hardware does, macOS switches back at the next chance.
        func isDone() -> Bool {
            guard let mode = CGDisplayCopyDisplayMode(id) else { return false }
            return SkyLight.links(id, mode: mode.ioDisplayModeID).current == link && (Framebuffer.link(id) ?? link) == link
        }
        if isDone() { return true }
        guard SkyLight.set(link, on: id) else { return false }
        return await settled(isDone)
    }

    private static func settled(_ done: () -> Bool) async -> Bool {
        for _ in 0..<24 {
            try? await Task.sleep(for: .milliseconds(250))
            if done() { return true }
        }
        return false
    }
}

private extension Mode {
    init(_ mode: CGDisplayMode) {
        let nativeFlag: UInt32 = 0x0200_0000   // kDisplayModeNativeFlag
        self.init(id: mode.ioDisplayModeID, width: mode.width, height: mode.height, pixelWidth: mode.pixelWidth,
                  pixelHeight: mode.pixelHeight, hz: mode.refreshRate, isNative: mode.ioFlags & nativeFlag != 0)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? { deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID }
}

/// The speed the Mac and each monitor agreed on.
enum Cables {
    struct Connection {
        var name: String
        var product: Int
        var cable: Cable
    }

    static func connected() -> [Connection] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOPortTransportStateDisplayPort"), &iterator)
                == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [Connection] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func value<T>(_ key: String) -> T? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? T
            }
            guard value("Active") == true, let name: String = value("ProductName"), let product: Int = value("ProductID"),
                  let lanes: Int = value("LaneCount"), lanes > 0, let rate: String = value("LinkRateDescription") else { continue }
            let port: String = value("ParentPortTypeDescription") ?? "DisplayPort"
            found.append(Connection(name: name, product: product,
                                    cable: Cable(port: port, rate: rate, lanes: lanes, maxLanes: value("MaxLaneCount") ?? lanes)))
        }
        return found
    }
}
