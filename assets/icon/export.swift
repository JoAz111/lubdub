// Run from the repository on a Mac with Icon Composer: swift assets/icon/export.swift
// Add --mac to rebuild only the legacy Mac icon from Lubdub.icon.
import AppKit

let folder = URL(fileURLWithPath: "assets/icon")
let files = FileManager.default

/// Draw a square image at the given width, centered on a transparent PNG of `side` pixels.
func png(_ image: NSImage, side: Int, width: Double, reduceNoise: Bool = false) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    if reduceNoise { NSGraphicsContext.current?.imageInterpolation = .high }
    let at = (Double(side) - width) / 2
    image.draw(in: NSRect(x: at, y: at, width: width, height: width))
    NSGraphicsContext.current?.flushGraphics()
    // Dithering in the glass fills makes the large legacy PNGs expensive to store.
    // Round opaque RGB channels to seven bits, preserving the antialiased outer edge.
    if reduceNoise, let pixels = bitmap.bitmapData {
        for y in 0..<side {
            let row = pixels + y * bitmap.bytesPerRow
            for x in stride(from: 0, to: side * 4, by: 4) where row[x + 3] == 255 {
                for c in x..<(x + 3) {
                    row[c] &= 0xfe
                }
            }
        }
    }
    return bitmap.representation(using: .png, properties: [:])!
}

/// Crop the flat artwork to its tile for Windows and Linux.
func png(_ side: Int) throws -> Data {
    let name = side <= 24 ? "lubdub-small.svg" : "lubdub.svg"
    let image = NSImage(data: try Data(contentsOf: folder.appendingPathComponent(name)))!
    return png(image, side: side, width: Double(side) * 1024 / 824)
}

/// Write an integer in the little-endian order used by ICO headers.
func bytes<T: FixedWidthInteger>(_ n: T) -> Data {
    withUnsafeBytes(of: n.littleEndian) { Data($0) }
}

/// Wait for each Apple tool and stop the export if it fails.
func run(_ path: String, _ arguments: [String]) throws {
    let tool = try Process.run(URL(fileURLWithPath: path), arguments: arguments)
    tool.waitUntilExit()
    if tool.terminationStatus != 0 {
        throw NSError(domain: path, code: Int(tool.terminationStatus))
    }
}

/// Render the default Mac tile at each resolution and restore the outer margin for older Macs.
func exportMac() throws {
    let temp = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let set = temp.appendingPathComponent("Lubdub.iconset")
    try files.createDirectory(at: set, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: temp) }
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let side = size * scale
            // Whole pixels on both sides keep the narrow gaps clear at 16 and 32 px.
            let margin = side == 16 ? 1 : Int((Double(side) * 100 / 1024).rounded())
            let width = side - 2 * margin
            let reduceNoise = side >= 256
            let tile = temp.appendingPathComponent("\(width).png")
            if !files.fileExists(atPath: tile.path) {
                try run("/Applications/Icon Composer.app/Contents/Executables/ictool", [
                    folder.appendingPathComponent("Lubdub.icon").path, "--export-image",
                    "--output-file", tile.path, "--platform", "macOS", "--rendition", "Default",
                    "--width", "\(width)", "--height", "\(width)",
                    "--scale", reduceNoise ? "3" : "1",
                    "--design-generation", "26"
                ])
            }
            let suffix = scale == 1 ? "" : "@2x"
            let file = set.appendingPathComponent("icon_\(size)x\(size)\(suffix).png")
            let image = NSImage(contentsOf: tile)!
            try png(image, side: side, width: Double(width), reduceNoise: reduceNoise)
                .write(to: file)
        }
    }
    try run("/usr/bin/iconutil", [
        "-c", "icns", set.path, "-o", folder.appendingPathComponent("lubdub.icns").path
    ])
}

try exportMac()
if CommandLine.arguments.contains("--mac") { exit(0) }

// Windows: a list of sizes, then a PNG for each.
let sides = [16, 20, 24, 32, 40, 48, 64, 256]
let images = try sides.map { try png($0) }
var ico = bytes(UInt16(0)) + bytes(UInt16(1)) + bytes(UInt16(sides.count))
var offset = 6 + 16 * sides.count
for (side, image) in zip(sides, images) {
    ico += Data([UInt8(side % 256), UInt8(side % 256), 0, 0])
    ico += bytes(UInt16(1)) + bytes(UInt16(32)) + bytes(UInt32(image.count)) + bytes(UInt32(offset))
    offset += image.count
}
images.forEach { ico += $0 }
try ico.write(to: folder.appendingPathComponent("lubdub.ico"))

// Linux: the usual icon theme sizes, beside the SVG.
let linux = folder.appendingPathComponent("linux")
try files.createDirectory(at: linux, withIntermediateDirectories: true)
for side in [16, 24, 32, 48, 64, 128, 256, 512] {
    try png(side).write(to: linux.appendingPathComponent("\(side).png"))
}
