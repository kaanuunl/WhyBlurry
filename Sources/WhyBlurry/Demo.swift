import AppKit
import SwiftUI
import WhyBlurryCore

/// Draws the menu with example monitors, for the picture in the README.
@MainActor
enum Demo {
    static var displays: [Display] {
        let ycc = Link(bits: 10, fullRange: false, encoding: .ycbcr422), rgb = Link(bits: 8, fullRange: true, encoding: .rgb)
        let deep = Link(bits: 10, fullRange: true, encoding: .rgb)
        let fast = Mode(id: 1, width: 2560, height: 1440, pixelWidth: 2560, pixelHeight: 1440, hz: 165, isNative: true)
        let smooth = Mode(id: 2, width: 2560, height: 1440, pixelWidth: 5120, pixelHeight: 2880, hz: 165)
        let retina = Mode(id: 1, width: 1920, height: 1080, pixelWidth: 3840, pixelHeight: 2160, hz: 60, isNative: true)
        return [
            Display(id: 1, uuid: "1", name: "27-inch gaming monitor", mode: fast, modes: [fast, smooth],
                    links: [1: [ycc, rgb]], link: ycc, widthMM: 597),
            Display(id: 2, uuid: "2", name: "4K office monitor", mode: retina, modes: [retina],
                    links: [1: [deep]], link: deep, widthMM: 597),
        ]
    }

    static func render(to file: URL) {
        _ = NSApplication.shared
        let view = NSHostingView(rootView: MenuView(store: Store(displays: displays)).background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        window.setContentSize(view.fittingSize)
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        let size = view.bounds.size
        guard let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        image.size = size
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: file)
    }
}
