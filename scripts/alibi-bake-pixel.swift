// Bakes the ALIBI pixel art for the app from the Codex sheets in
// studio/alibi/sheets. Run from the repo root:
//   swift scripts/alibi-bake-pixel.swift          the country house
//   swift scripts/alibi-bake-pixel.swift neon     a skin, from sheets/neon, as alibi-neon-*
// The country house bakes at 64 art pixels per tile and 48 colours. A skin
// bakes at 128 and 128 colours: its sheets are drawn from a mockup, and at
// 64 and 48 the faces, glows and fine trims of that art turned to mush.
// It writes ALIBI/Resources/Pixel: three 4x4 atlases of 64 px tiles
// (walls, furniture, people) and one repeat crop per floor (floor-NN.png).
// Each art pixel is the most common colour among 16 taps in the middle of its
// block, quantised to 5 bits per channel. A sheet with an -hd version uses it.
// Then the art rules (issues #24 to #27), in this order:
//   1. Magenta and magenta-tinted pixels become transparent on sprite sheets.
//   2. Each furniture sprite is moved to the bottom centre of its cell, with a
//      margin, and scaled down if it is too big: furniture stays in its cell.
//   3. Every tile is snapped to one shared palette built from all sheets.
//   4. Furniture and people get a 1 art pixel dark outline.
// The studio page reads these files too, so the art has one source.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let skin = CommandLine.arguments.dropFirst().first
let sheets = URL(fileURLWithPath: "studio/alibi/sheets" + (skin.map { "/\($0)" } ?? ""))
let prefix = "alibi" + (skin.map { "-\($0)" } ?? "")
let res = skin == nil ? 64 : 128
let colours = skin == nil ? 48 : 128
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

/// Magenta and the soft pink the model leaves where magenta meets the art.
func isMagenta(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool {
    let lo = Double(min(r, b))
    return r > 140 && b > 140 && Double(g) < lo * 0.6
}

func blank(_ w: Int, _ h: Int) -> Pixels { Pixels(width: w, height: h, data: [UInt8](repeating: 0, count: w * h * 4)) }

/// Furniture stays in its cell: the sprite's bounding box moves to the
/// bottom centre with a margin, scaled down (nearest neighbour) if needed.
func fitInCell(_ tile: Pixels, margin: Int = res * 3 / 64) -> Pixels {
    var minX = res, minY = res, maxX = -1, maxY = -1
    for y in 0..<res { for x in 0..<res where tile[x, y, 3] > 0 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    } }
    guard maxX >= 0 else { return tile }
    let w = maxX - minX + 1, h = maxY - minY + 1
    let room = res - 2 * margin
    let scale = min(1.0, Double(room) / Double(max(w, h)))
    let sw = max(1, Int(Double(w) * scale)), sh = max(1, Int(Double(h) * scale))
    let ox = (res - sw) / 2, oy = res - margin - sh
    var out = blank(res, res)
    for y in 0..<sh { for x in 0..<sw {
        let sx = minX + min(w - 1, Int(Double(x) / scale)), sy = minY + min(h - 1, Int(Double(y) / scale))
        for ch in 0..<4 { out[ox + x, oy + y, ch] = tile[sx, sy, ch] }
    } }
    return out
}

/// One palette for every tile: k-means over the colours of all tiles,
/// started from colours spread evenly by brightness, so the bake is stable.
func buildPalette(_ tiles: [Pixels], size: Int) -> [(Double, Double, Double)] {
    var counts: [Int: (n: Double, r: Double, g: Double, b: Double)] = [:]
    for t in tiles { for i in stride(from: 0, to: t.data.count, by: 4) where t.data[i + 3] > 0 {
        let r = t.data[i], g = t.data[i + 1], b = t.data[i + 2]
        let k = Int(r >> 3) << 10 | Int(g >> 3) << 5 | Int(b >> 3)
        let e = counts[k] ?? (0, 0, 0, 0)
        counts[k] = (e.n + 1, e.r + Double(r), e.g + Double(g), e.b + Double(b))
    } }
    let colours = counts.keys.sorted().map { k -> (n: Double, c: (Double, Double, Double)) in
        let e = counts[k]!
        return (e.n, (e.r / e.n, e.g / e.n, e.b / e.n))
    }
    let byLight = colours.sorted { ($0.c.0 + $0.c.1 + $0.c.2) < ($1.c.0 + $1.c.1 + $1.c.2) }
    var centres = (0..<size).map { byLight[$0 * (byLight.count - 1) / max(1, size - 1)].c }
    for _ in 0..<12 {
        var sums = [(Double, Double, Double, Double)](repeating: (0, 0, 0, 0), count: size)
        for col in colours {
            let i = nearest(col.c, centres)
            sums[i].0 += col.n; sums[i].1 += col.c.0 * col.n; sums[i].2 += col.c.1 * col.n; sums[i].3 += col.c.2 * col.n
        }
        for i in 0..<size where sums[i].0 > 0 { centres[i] = (sums[i].1 / sums[i].0, sums[i].2 / sums[i].0, sums[i].3 / sums[i].0) }
    }
    return centres
}

func nearest(_ c: (Double, Double, Double), _ palette: [(Double, Double, Double)]) -> Int {
    var best = 0, bestD = Double.infinity
    for (i, p) in palette.enumerated() {
        // Weighted for the eye: green counts most, blue least.
        let d = 2 * (c.0 - p.0) * (c.0 - p.0) + 4 * (c.1 - p.1) * (c.1 - p.1) + 3 * (c.2 - p.2) * (c.2 - p.2)
        if d < bestD { bestD = d; best = i }
    }
    return best
}

func snap(_ tile: Pixels, _ palette: [(Double, Double, Double)]) -> Pixels {
    var out = tile
    for i in stride(from: 0, to: out.data.count, by: 4) where out.data[i + 3] > 0 {
        let p = palette[nearest((Double(out.data[i]), Double(out.data[i + 1]), Double(out.data[i + 2])), palette)]
        out.data[i] = UInt8(p.0.rounded()); out.data[i + 1] = UInt8(p.1.rounded()); out.data[i + 2] = UInt8(p.2.rounded())
    }
    return out
}

/// A 1 art pixel outline: every clear pixel that touches the sprite.
let outlineColour: (UInt8, UInt8, UInt8) = (0x2A, 0x1A, 0x14)
func outlined(_ tile: Pixels) -> Pixels {
    var out = tile
    for y in 0..<tile.height { for x in 0..<tile.width where tile[x, y, 3] == 0 {
        let touches = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)].contains { nx, ny in
            nx >= 0 && ny >= 0 && nx < tile.width && ny < tile.height && tile[nx, ny, 3] > 0
        }
        if touches {
            out[x, y, 0] = outlineColour.0; out[x, y, 1] = outlineColour.1; out[x, y, 2] = outlineColour.2; out[x, y, 3] = 255
        }
    } }
    return out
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
            let clear = key && isMagenta(best.r, best.g, best.b)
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
/// Largest mean colour difference (sum of three channels) that still counts as a repeat.
let repeatTolerance = 24.0

/// A tile with no clean repeat tiles seamlessly as a 2 by 2 block of itself
/// and its mirror images: every edge meets its own reflection.
func mirrored(_ tile: Pixels) -> Pixels {
    var out = blank(res * 2, res * 2)
    for y in 0..<(res * 2) { for x in 0..<(res * 2) {
        let sx = x < res ? x : 2 * res - 1 - x, sy = y < res ? y : 2 * res - 1 - y
        for ch in 0..<4 { out[x, y, ch] = tile[sx, sy, ch] }
    } }
    return out
}

/// The period is measured on the unsnapped tile: palette snapping flattens a
/// texture enough that a tiny shift looks like a repeat.
func repeatCrop(_ tile: Pixels, from source: Pixels) -> Pixels {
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
    /// A shift counts as a repeat only when the tile really matches itself
    /// there; an organic texture (stone, marble, carpet pile) has none.
    func best(_ vertical: Bool) -> Int? {
        let range = (res / 8)...(res * 3 / 4)
        let scores = range.map { p in (p, vertical ? err(0, p) : err(p, 0)) }
        let minimum = scores.map(\.1).min()!
        guard minimum < repeatTolerance else { return nil }
        return scores.first { $0.1 <= minimum * 1.2 + 2 }!.0
    }
    guard let pw = best(false), let ph = best(true) else { return mirrored(source) }
    let ox = (res - pw) / 2, oy = (res - ph) / 2
    var crop = Pixels(width: pw, height: ph, data: [UInt8](repeating: 0, count: pw * ph * 4))
    for y in 0..<ph { for x in 0..<pw { for ch in 0..<4 { crop[x, y, ch] = source[ox + x, oy + y, ch] } } }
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
let floors = cut(load("floors"), key: false)
let walls = cut(load("walls"), key: false)
let furniture = cut(load("furniture"), key: true).map { fitInCell($0) }
let people = cut(load("people"), key: true)
let palette = buildPalette(floors + walls + furniture + people, size: colours)
print("palette: \(palette.count) colours")
write(atlas(walls.map { snap($0, palette) }), "\(prefix)-walls.png")
write(atlas(furniture.map { outlined(snap($0, palette)) }), "\(prefix)-furniture.png")
write(atlas(people.map { outlined(snap($0, palette)) }), "\(prefix)-people.png")
for (i, tile) in floors.enumerated() {
    let crop = repeatCrop(tile, from: snap(tile, palette))
    write(crop, String(format: "%@-floor-%02d.png", prefix, i))
}
