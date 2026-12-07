// Bakes the ALIBI pixel art for the app from the Codex sheets in
// studio/alibi/sheets. Run from the repo root:
//   swift scripts/alibi-bake-pixel.swift
// It writes ALIBI/Resources/Pixel: three 4x4 atlases of 64 px tiles
// (walls, furniture, people) and one repeat crop per floor (floor-NN.png).
// The cut matches studio/alibi/index.html: each art pixel is the most common
// colour among 16 taps in the middle of its block, quantised to 5 bits per
// channel; magenta becomes transparent on sprite sheets. A sheet with an
// -hd version uses it.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let res = 64
let sheets = URL(fileURLWithPath: "studio/alibi/sheets")
let out = URL(fileURLWithPath: "ALIBI/Resources/Pixel")

struct Pixels {
    var width: Int, height: Int, data: [UInt8]
    subscript(x: Int, y: Int, ch: Int) -> UInt8 {
        get { data[(y * width + x) * 4 + ch] }
        set { data[(y * width + x) * 4 + ch] = newValue }
    }
}

func load(_ name: String) -> Pixels {
    let hd = sheets.appendingPathComponent("\(name)-hd.png")
    let url = FileManager.default.fileExists(atPath: hd.path) ? hd : sheets.appendingPathComponent("\(name).png")
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(url.path)") }
    var p = Pixels(width: image.width, height: image.height, data: [UInt8](repeating: 0, count: image.width * image.height * 4))
    p.data.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    print("\(name): \(url.lastPathComponent) \(image.width)x\(image.height)")
    return p
}

/// The 16 tiles of a sheet, res x res each.
func cut(_ sheet: Pixels, key: Bool) -> [Pixels] {
    let cellPx = Double(sheet.width) / 4, block = cellPx / Double(res)
    let taps = [0.3, 0.43, 0.57, 0.7]
    return (0..<16).map { t in
        let ox = Double(t % 4) * cellPx, oy = Double(t / 4) * cellPx
        var tile = Pixels(width: res, height: res, data: [UInt8](repeating: 0, count: res * res * 4))
        for y in 0..<res { for x in 0..<res {
            var counts: [Int: Int] = [:]
            var best = (n: 0, r: UInt8(0), g: UInt8(0), b: UInt8(0))
            for fy in taps { for fx in taps {
                let px = min(sheet.width - 1, Int(ox + (Double(x) + fx) * block))
                let py = min(sheet.height - 1, Int(oy + (Double(y) + fy) * block))
                let r = sheet[px, py, 0], g = sheet[px, py, 1], b = sheet[px, py, 2]
                let k = Int(r >> 3) << 10 | Int(g >> 3) << 5 | Int(b >> 3)
                let n = (counts[k] ?? 0) + 1
                counts[k] = n
                if n > best.n { best = (n, r, g, b) }
            } }
            let magenta = best.r > 200 && best.g < 90 && best.b > 200
            let clear = key && magenta
            tile[x, y, 0] = clear ? 0 : best.r
            tile[x, y, 1] = clear ? 0 : best.g
            tile[x, y, 2] = clear ? 0 : best.b
            tile[x, y, 3] = clear ? 0 : 255
        } }
        return tile
    }
}

/// The smallest shift along each axis that maps a floor tile onto itself,
/// then the centred crop of that size: it repeats without a seam.
func repeatCrop(_ tile: Pixels) -> Pixels {
    func err(_ px: Int, _ py: Int) -> Double {
        var sum = 0.0, count = 0.0
        var y = 2
        while y + py < res - 2 { var x = 2
            while x + px < res - 2 {
                for ch in 0..<3 { sum += abs(Double(tile[x, y, ch]) - Double(tile[x + px, y + py, ch])) }
                count += 1; x += 1 }
            y += 1 }
        return sum / count
    }
    func best(_ vertical: Bool) -> Int {
        let range = (res / 8)...(res * 3 / 4)
        let scores = range.map { p in (p, vertical ? err(0, p) : err(p, 0)) }
        let minimum = scores.map(\.1).min()!
        return scores.first { $0.1 <= minimum * 1.2 + 2 }!.0
    }
    let pw = best(false), ph = best(true)
    let ox = (res - pw) / 2, oy = (res - ph) / 2
    var crop = Pixels(width: pw, height: ph, data: [UInt8](repeating: 0, count: pw * ph * 4))
    for y in 0..<ph { for x in 0..<pw { for ch in 0..<4 { crop[x, y, ch] = tile[ox + x, oy + y, ch] } } }
    return crop
}

func atlas(_ tiles: [Pixels]) -> Pixels {
    var a = Pixels(width: res * 4, height: res * 4, data: [UInt8](repeating: 0, count: res * res * 64))
    for (t, tile) in tiles.enumerated() {
        for y in 0..<res { for x in 0..<res { for ch in 0..<4 {
            a[(t % 4) * res + x, (t / 4) * res + y, ch] = tile[x, y, ch]
        } } }
    }
    return a
}

func write(_ p: Pixels, _ name: String) {
    var data = p.data
    let image = data.withUnsafeMutableBytes { buf in
        CGContext(data: buf.baseAddress, width: p.width, height: p.height, bitsPerComponent: 8, bytesPerRow: p.width * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
    }
    let url = out.appendingPathComponent(name)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
write(atlas(cut(load("walls"), key: false)), "alibi-walls.png")
write(atlas(cut(load("furniture"), key: true)), "alibi-furniture.png")
write(atlas(cut(load("people"), key: true)), "alibi-people.png")
for (i, tile) in cut(load("floors"), key: false).enumerated() {
    let crop = repeatCrop(tile)
    write(crop, String(format: "alibi-floor-%02d.png", i))
    print("floor \(i): repeat \(crop.width)x\(crop.height)")
}
