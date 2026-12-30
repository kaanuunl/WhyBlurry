// Draws the app icon and the before/after picture. Run: swift scripts/images.swift <folder>
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "docs")

func bitmap(_ width: Int, _ height: Int, draw: () -> Void) -> NSBitmapImageRep {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
                                 hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: width * 4, bitsPerPixel: 32)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return image
}

func save(_ image: NSBitmapImageRep, _ name: String) {
    try! image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}

// MARK: Before and after

/// What 4:2:2 does: brightness is kept for every pixel, color is averaged over each pair.
func shareColor(_ image: NSBitmapImageRep) {
    let data = image.bitmapData!
    for y in 0..<image.pixelsHigh {
        for x in stride(from: 0, to: image.pixelsWide - 1, by: 2) {
            let pair = [y * image.bytesPerRow + x * 4, y * image.bytesPerRow + (x + 1) * 4]
            var luma: [Double] = [], cb = 0.0, cr = 0.0
            for i in pair {
                let r = Double(data[i]), g = Double(data[i + 1]), b = Double(data[i + 2])
                let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                luma.append(l)
                cb += (b - l) / 1.8556 / 2
                cr += (r - l) / 1.5748 / 2
            }
            for (i, l) in zip(pair, luma) {
                let r = l + 1.5748 * cr, b = l + 1.8556 * cb
                let g = (l - 0.2126 * r - 0.0722 * b) / 0.7152
                for (offset, value) in [r, g, b].enumerated() { data[i + offset] = UInt8(max(0, min(255, value.rounded()))) }
            }
        }
    }
}

let sample = bitmap(116, 54) {
    NSColor(red: 0.09, green: 0.10, blue: 0.14, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: 116, height: 54).fill()
    NSColor(red: 0, green: 0, blue: 0.85, alpha: 1).setFill()
    NSRect(x: 0, y: 27, width: 116, height: 27).fill()
    func text(_ parts: [(String, NSColor)], y: CGFloat) {
        let line = NSMutableAttributedString()
        for (string, color) in parts {
            line.append(NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: color]))
        }
        line.draw(at: NSPoint(x: 9, y: y))
    }
    let red = NSColor(red: 1, green: 0.15, blue: 0.2, alpha: 1), green = NSColor(red: 0.3, green: 0.95, blue: 0.4, alpha: 1)
    text([("Why is it blurry?", red)], y: 33)
    text([("let ", red), ("text = ", .white), ("\"sharp\"", green)], y: 6)
}
let blurry = sample.copy() as! NSBitmapImageRep
shareColor(blurry)

let zoom = 7, gap = 24, top = 56
let wide = sample.pixelsWide * zoom, high = sample.pixelsHigh * zoom
save(bitmap(wide * 2 + gap * 3, high + top + gap) {
    NSColor(red: 0.05, green: 0.05, blue: 0.07, alpha: 1).setFill()
    NSRect(x: 0, y: 0, width: wide * 2 + gap * 3, height: high + top + gap).fill()
    NSGraphicsContext.current!.imageInterpolation = .none
    for (index, (image, title)) in [(blurry, "YCbCr 4:2:2"), (sample, "RGB")].enumerated() {
        let x = gap + index * (wide + gap)
        image.draw(in: NSRect(x: x, y: gap, width: wide, height: high), from: .zero, operation: .copy, fraction: 1,
                   respectFlipped: false, hints: [.interpolation: NSImageInterpolation.none.rawValue])
        NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 24, weight: .semibold),
                                                       .foregroundColor: NSColor(white: 0.85, alpha: 1)])
            .draw(at: NSPoint(x: x, y: gap + high + 12))
    }
}, "before-after.png")

// MARK: Icon

func icon(_ size: Int) -> NSBitmapImageRep {
    bitmap(size, size) {
        let s = CGFloat(size) / 1024
        let tile = NSBezierPath(roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), xRadius: 186 * s, yRadius: 186 * s)
        NSGradient(starting: NSColor(red: 0.20, green: 0.42, blue: 1, alpha: 1), ending: NSColor(red: 0.42, green: 0.16, blue: 0.86, alpha: 1))!
            .draw(in: tile, angle: -60)
        let text = NSAttributedString(string: "Aa", attributes: [.font: NSFont.systemFont(ofSize: 470 * s, weight: .bold), .foregroundColor: NSColor.white])
        let origin = NSPoint(x: 512 * s - text.size().width / 2, y: 512 * s - text.size().height / 2)
        // The left half is out of focus, the right half is sharp.
        let letters = bitmap(size, size) { text.draw(at: origin) }
        let blur = CIFilter(name: "CIGaussianBlur", parameters: ["inputImage": CIImage(bitmapImageRep: letters)!, "inputRadius": 26 * s])!
        for (left, image) in [(true, blur.outputImage!), (false, CIImage(bitmapImageRep: letters)!)] {
            NSGraphicsContext.saveGraphicsState()
            tile.addClip()
            NSRect(x: left ? 0 : 512 * s, y: 0, width: 512 * s, height: CGFloat(size)).clip()
            image.draw(at: .zero, from: NSRect(x: 0, y: 0, width: size, height: size), operation: .sourceOver, fraction: 1)
            NSGraphicsContext.restoreGraphicsState()
        }
        NSColor(white: 1, alpha: 0.35).setFill()
        NSRect(x: 509 * s, y: 210 * s, width: 6 * s, height: 604 * s).fill()
    }
}
let set = folder.appendingPathComponent("AppIcon.iconset")
try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    save(icon(size), "AppIcon.iconset/icon_\(size)x\(size).png")
    save(icon(size * 2), "AppIcon.iconset/icon_\(size)x\(size)@2x.png")
}
save(icon(256), "icon.png")
