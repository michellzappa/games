// Bakes TIDE's art for the app from the Nano Banana 3 sheets in
// studio/tide/sheets (scripts/tide-art-nb3.py). Run from the repo root:
//   swift scripts/tide-bake-pixel.swift
// Every sheet is a 4x4 grid of 512 px cells drawn in 4x4 image-pixel art
// blocks, so a 128 px bake is one art pixel per output pixel. Sprites are
// cropped to their opaque box (stray specks ignored) and centred; ground
// cells are scaled whole. The app icon is the icon sheet at 1024 px.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let sheets = URL(fileURLWithPath: "studio/tide/sheets")
let out = URL(fileURLWithPath: "TIDE/Resources/Pixel")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let creatures = ["starfish", "shell", "crab", "shrimp", "urchin", "bud", "seaweed", "pearl"]

func load(_ name: String) -> CGImage {
    let url = sheets.appendingPathComponent("\(name)-hd.png")
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(url.path)") }
    return image
}

func rgba(_ image: CGImage) -> (CGContext, UnsafeMutablePointer<UInt8>) {
    let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return (ctx, ctx.data!.assumingMemoryBound(to: UInt8.self))
}

/// The opaque box of a cell, in top-left image coordinates: rows and
/// columns with at least 6 opaque pixels, so loose specks do not count.
func opaqueBox(_ px: UnsafeMutablePointer<UInt8>, width: Int, cell: CGRect) -> CGRect {
    var rows = [Int](repeating: 0, count: Int(cell.height)), cols = [Int](repeating: 0, count: Int(cell.width))
    for y in 0..<Int(cell.height) {
        for x in 0..<Int(cell.width) where px[((Int(cell.minY) + y) * width + Int(cell.minX) + x) * 4 + 3] > 128 {
            rows[y] += 1; cols[x] += 1
        }
    }
    let r = rows.indices.filter { rows[$0] >= 6 }, c = cols.indices.filter { cols[$0] >= 6 }
    guard let r0 = r.first, let r1 = r.last, let c0 = c.first, let c1 = c.last else { return cell }
    return CGRect(x: cell.minX + CGFloat(c0), y: cell.minY + CGFloat(r0), width: CGFloat(c1 - c0 + 1), height: CGFloat(r1 - r0 + 1))
}

func save(_ image: CGImage, _ name: String) {
    let url = out.appendingPathComponent("\(name).png")
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

/// Draws `crop` of `image` into a size x size canvas with nearest-neighbour
/// sampling. `fill` stretches to the canvas; otherwise the crop keeps its
/// aspect and sits centred with `margin` px around it.
func bake(_ image: CGImage, crop: CGRect, size: Int, fill: Bool, margin: CGFloat = 4) -> CGImage {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    let part = image.cropping(to: crop)!
    var target = CGRect(x: 0, y: 0, width: size, height: size)
    if !fill {
        let s = (CGFloat(size) - margin * 2) / max(crop.width, crop.height)
        let w = (crop.width * s).rounded(), h = (crop.height * s).rounded()
        target = CGRect(x: ((CGFloat(size) - w) / 2).rounded(), y: ((CGFloat(size) - h) / 2).rounded(), width: w, height: h)
    }
    ctx.draw(part, in: target)
    return ctx.makeImage()!
}

func cells(_ name: String, size: Int, fill: Bool, crop: Bool, names: (Int) -> String) {
    let image = load(name)
    let (ctx, px) = rgba(image)
    defer { withExtendedLifetime(ctx) {} }
    let side = CGFloat(image.width / 4)
    for i in 0..<16 {
        let cell = CGRect(x: CGFloat(i % 4) * side, y: CGFloat(i / 4) * side, width: side, height: side)
        let box = crop ? opaqueBox(px, width: image.width, cell: cell) : cell.insetBy(dx: 8, dy: 8)
        save(bake(image, crop: box, size: size, fill: fill), names(i))
    }
    print("\(name): 16 cells")
}

cells("sand", size: 128, fill: true, crop: false) { String(format: "tide-sand-%02d", $0) }
cells("stones", size: 128, fill: true, crop: true) { String(format: "tide-stone-%02d", $0) }
cells("creatures", size: 128, fill: false, crop: true) { $0 < 8 ? "tide-creature-\(creatures[$0])" : "tide-anemone-\(creatures[$0 - 8])" }

let icon = load("icon")
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 1024 * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.interpolationQuality = .none
ctx.draw(icon, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
let iconURL = URL(fileURLWithPath: "TIDE/Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png")
let dest = CGImageDestinationCreateWithURL(iconURL as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
CGImageDestinationFinalize(dest)
print("icon: 1024")
