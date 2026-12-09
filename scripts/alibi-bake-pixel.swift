// Bakes the ALIBI art for the app from the Nano Banana 3 sheets in
// studio/alibi/sheets. Run from the repo root:
//   swift scripts/alibi-bake-pixel.swift          the country house
//   swift scripts/alibi-bake-pixel.swift neon     a skin, from sheets/neon, as alibi-neon-*
// Bakes at 128 px per tile across all themes using crisp 4x4-tap mode
// voting, one shared 128-colour world palette, and a clean 1-px dark
// outline on light/mid foreground edges. Supports native RGBA and legacy
// magenta-keyed sheets. The studio page reads these files too.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let env = ProcessInfo.processInfo.environment
let skin = CommandLine.arguments.dropFirst().first
let sheets = URL(fileURLWithPath: env["ALIBI_SHEETS_DIR"] ?? ("studio/alibi/sheets" + (skin.map { "/\($0)" } ?? "")))
let prefix = "alibi" + (skin.map { "-\($0)" } ?? "")
let res = env["ALIBI_RES"].flatMap(Int.init) ?? 128
let colours = env["ALIBI_COLOURS"].flatMap(Int.init) ?? 192
let mode = env["ALIBI_MODE"] ?? "pixel"
let out = URL(fileURLWithPath: env["ALIBI_OUT_DIR"] ?? "ALIBI/Resources/Pixel")

struct Pixels {
    var width: Int, height: Int, data: [UInt8]
    subscript(x: Int, y: Int, ch: Int) -> UInt8 {
        get { data[(y * width + x) * 4 + ch] }
        set { data[(y * width + x) * 4 + ch] = newValue }
    }
}

func load(_ name: String) -> CGImage {
    let hd = sheets.appendingPathComponent("\(name)-hd.png")
    let url = FileManager.default.fileExists(atPath: hd.path) ? hd : sheets.appendingPathComponent("\(name).png")
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(url.path)") }
    print("\(name): \(url.lastPathComponent) \(image.width)x\(image.height)")
    return image
}

func toPixels(_ image: CGImage) -> Pixels {
    var p = Pixels(width: image.width, height: image.height, data: [UInt8](repeating: 0, count: image.width * image.height * 4))
    p.data.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return p
}

func toCGImage(_ p: Pixels) -> CGImage {
    var data = p.data
    return data.withUnsafeMutableBytes { buf in
        CGContext(data: buf.baseAddress, width: p.width, height: p.height, bitsPerComponent: 8, bytesPerRow: p.width * 4,
                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
    }
}

/// Magenta and the soft pink the legacy model left where magenta meets the art.
func isMagenta(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool {
    let lo = Double(min(r, b))
    return r > 140 && b > 140 && Double(g) < lo * 0.6
}

func blank(_ w: Int, _ h: Int) -> Pixels { Pixels(width: w, height: h, data: [UInt8](repeating: 0, count: w * h * 4)) }

/// Rectify a 1-point trapezoidal floor sprite (like a tapered rug or
/// deck grate) into an axis-aligned rectangle while skipping organic shapes.
func rectifyTrapezoid(_ tile: Pixels) -> Pixels {
    var minY = res, maxY = -1
    for y in 0..<res { for x in 0..<res where tile[x, y, 3] > 20 {
        minY = min(minY, y); maxY = max(maxY, y)
    } }
    let h = maxY - minY + 1
    guard maxY > minY, h >= res / 6 else { return tile }

    let yStart = minY + h / 8, yEnd = maxY - h / 8
    var pts: [(y: Double, l: Double, r: Double)] = []
    for y in yStart...yEnd {
        var rowMin = res, rowMax = -1
        for x in 0..<res where tile[x, y, 3] > 20 {
            rowMin = min(rowMin, x); rowMax = max(rowMax, x)
        }
        if rowMax > rowMin { pts.append((Double(y), Double(rowMin), Double(rowMax))) }
    }
    guard pts.count >= 8 else { return tile }

    func fitLine(_ vals: [(Double, Double)]) -> (a: Double, b: Double, err: Double) {
        let n = Double(vals.count)
        let my = vals.reduce(0.0) { $0 + $1.0 } / n
        let mx = vals.reduce(0.0) { $0 + $1.1 } / n
        let denom = vals.reduce(0.0) { $0 + ($1.0 - my) * ($1.0 - my) }
        guard denom > 1e-6 else { return (0, mx, 999) }
        let a = vals.reduce(0.0) { $0 + ($1.0 - my) * ($1.1 - mx) } / denom
        let b = mx - a * my
        let err = vals.reduce(0.0) { $0 + abs($1.1 - (a * $1.0 + b)) } / n
        return (a, b, err)
    }

    let leftFit = fitLine(pts.map { ($0.y, $0.l) })
    let rightFit = fitLine(pts.map { ($0.y, $0.r) })
    let topW = (rightFit.a * Double(minY) + rightFit.b) - (leftFit.a * Double(minY) + leftFit.b)
    let botW = (rightFit.a * Double(maxY) + rightFit.b) - (leftFit.a * Double(maxY) + leftFit.b)
    guard leftFit.a < -0.04, rightFit.a > 0.04,
          leftFit.err < 4.0, rightFit.err < 4.0,
          botW > 0, topW > 0, topW < botW * 0.95 else {
        return tile
    }

    let dstL = leftFit.a * Double(maxY) + leftFit.b
    let dstR = rightFit.a * Double(maxY) + rightFit.b
    let dstW = max(1.0, dstR - dstL)
    var out = blank(res, res)
    for y in minY...maxY {
        let srcL = leftFit.a * Double(y) + leftFit.b
        let srcR = rightFit.a * Double(y) + rightFit.b
        let srcW = max(1.0, srcR - srcL)
        let x0 = max(0, Int(floor(dstL)) - 2), x1 = min(res - 1, Int(ceil(dstR)) + 2)
        for dx in x0...x1 {
            let u = (Double(dx) - dstL) / dstW
            let sx = Int((srcL + u * srcW).rounded())
            guard sx >= 0, sx < res, tile[sx, y, 3] > 20 else { continue }
            for ch in 0..<4 { out[dx, y, ch] = tile[sx, y, ch] }
        }
    }
    print("  rectified slot 10 rug: slope (\(String(format: "%.2f", leftFit.a)), \(String(format: "%.2f", rightFit.a)))")
    return out
}

/// Furniture stays in its cell: the sprite's bounding box moves to the
/// dead centre (vertically and horizontally) with a margin, scaled if needed.
func fitInCell(_ tile: Pixels, margin: Int = max(1, res * 3 / 64)) -> Pixels {
    var minX = res, minY = res, maxX = -1, maxY = -1
    for y in 0..<res { for x in 0..<res where tile[x, y, 3] > 20 {
        minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
    } }
    guard maxX >= 0 else { return tile }
    let w = maxX - minX + 1, h = maxY - minY + 1
    let room = res - 2 * margin
    let scale = min(1.0, Double(room) / Double(max(w, h)))
    let sw = max(1, Int((Double(w) * scale).rounded())), sh = max(1, Int((Double(h) * scale).rounded()))
    let ox = (res - sw) / 2, oy = (res - sh) / 2
    let cropped = toCGImage(tile).cropping(to: CGRect(x: minX, y: minY, width: w, height: h))!
    var out = blank(res, res)
    out.data.withUnsafeMutableBytes { buf in
        let ctx = CGContext(data: buf.baseAddress, width: res, height: res, bitsPerComponent: 8,
                            bytesPerRow: res * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.interpolationQuality = mode == "smooth" ? .high : .none
        // CoreGraphics origin is bottom-left, so flip y to centre sprite (`oy` from top).
        ctx.draw(cropped, in: CGRect(x: ox, y: res - oy - sh, width: sw, height: sh))
    }
    if mode != "smooth" {
        for i in stride(from: 0, to: out.data.count, by: 4) {
            if out.data[i + 3] < 128 {
                out.data[i] = 0; out.data[i + 1] = 0; out.data[i + 2] = 0; out.data[i + 3] = 0
            } else {
                out.data[i + 3] = 255
            }
        }
    }
    return out
}

func buildPalette(_ tiles: [Pixels], size: Int) -> [(Double, Double, Double)] {
    var counts: [Int: (n: Double, r: Double, g: Double, b: Double)] = [:]
    for t in tiles { for i in stride(from: 0, to: t.data.count, by: 4) where t.data[i + 3] > 0 {
        let r = t.data[i], g = t.data[i + 1], b = t.data[i + 2]
        let k = Int(r >> 3) << 10 | Int(g >> 3) << 5 | Int(b >> 3)
        let hi = max(r, max(g, b)), lo = min(r, min(g, b))
        let sat = hi > 0 ? Double(hi - lo) / Double(hi) : 0
        let w = 1.0 + 3.0 * sat
        let e = counts[k] ?? (0, 0, 0, 0)
        counts[k] = (e.n + w, e.r + Double(r) * w, e.g + Double(g) * w, e.b + Double(b) * w)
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

let outlineColour: (UInt8, UInt8, UInt8) = (0x1E, 0x18, 0x22)
func outlined(_ tile: Pixels) -> Pixels {
    var out = tile
    for y in 0..<tile.height { for x in 0..<tile.width where tile[x, y, 3] == 0 {
        let touchesLightEdge = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)].contains { nx, ny in
            guard nx >= 0, ny >= 0, nx < tile.width, ny < tile.height, tile[nx, ny, 3] > 0 else { return false }
            return Int(tile[nx, ny, 0]) + Int(tile[nx, ny, 1]) + Int(tile[nx, ny, 2]) > 120
        }
        if touchesLightEdge {
            out[x, y, 0] = outlineColour.0; out[x, y, 1] = outlineColour.1; out[x, y, 2] = outlineColour.2; out[x, y, 3] = 255
        }
    } }
    return out
}

/// Cut 16 tiles at `res x res` via 4x4-tap mode voting, preserving crisp pixel edges.
func cut(_ image: CGImage, key: Bool) -> (tiles: [Pixels], hasNativeAlpha: Bool) {
    let sheet = toPixels(image)
    var alphaSamples = 0
    let totalSamples = max(1, (sheet.width / 8) * (sheet.height / 8))
    if key {
        var y = 0
        while y < sheet.height {
            var x = 0
            while x < sheet.width {
                if sheet[x, y, 3] < 128 { alphaSamples += 1 }
                x += 8
            }
            y += 8
        }
    }
    let hasAlpha = key && Double(alphaSamples) / Double(totalSamples) >= 0.05
    if key { print("  key mode: \(hasAlpha ? "native RGBA alpha (4x4 mode vote)" : "legacy magenta fallback")") }

    if mode == "smooth" {
        let cellW = image.width / 4, cellH = image.height / 4
        let tiles = (0..<16).map { t -> Pixels in
            let cropRect = CGRect(x: (t % 4) * cellW, y: (t / 4) * cellH, width: cellW, height: cellH)
            let cell = image.cropping(to: cropRect)!
            var p = blank(res, res)
            p.data.withUnsafeMutableBytes { buf in
                let ctx = CGContext(data: buf.baseAddress, width: res, height: res, bitsPerComponent: 8,
                                    bytesPerRow: res * 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.interpolationQuality = .high
                ctx.draw(cell, in: CGRect(x: 0, y: 0, width: res, height: res))
            }
            return p
        }
        return (tiles, hasAlpha)
    }

    let cellPx = Double(sheet.width) / 4, block = cellPx / Double(res)
    let taps = [0.3, 0.43, 0.57, 0.7]
    let tiles = (0..<16).map { t -> Pixels in
        let ox = Double(t % 4) * cellPx, oy = Double(t / 4) * cellPx
        var tile = blank(res, res)
        for y in 0..<res { for x in 0..<res {
            var counts: [Int: Int] = [:]
            var best = (n: 0, r: UInt8(0), g: UInt8(0), b: UInt8(0))
            var clearCount = 0
            for fy in taps { for fx in taps {
                let px = min(sheet.width - 1, Int(ox + (Double(x) + fx) * block))
                let py = min(sheet.height - 1, Int(oy + (Double(y) + fy) * block))
                let r = sheet[px, py, 0], g = sheet[px, py, 1], b = sheet[px, py, 2], a = sheet[px, py, 3]
                if key {
                    if hasAlpha {
                        if a < 128 { clearCount += 1; continue }
                    } else if isMagenta(r, g, b) {
                        clearCount += 1; continue
                    }
                }
                let k = Int(r >> 3) << 10 | Int(g >> 3) << 5 | Int(b >> 3)
                let n = (counts[k] ?? 0) + 1
                counts[k] = n
                if n > best.n { best = (n, r, g, b) }
            } }
            let clear = key && (clearCount >= 8 || best.n == 0)
            tile[x, y, 0] = clear ? 0 : best.r
            tile[x, y, 1] = clear ? 0 : best.g
            tile[x, y, 2] = clear ? 0 : best.b
            tile[x, y, 3] = clear ? 0 : 255
        } }
        return tile
    }
    return (tiles, hasAlpha)
}

let repeatTolerance = 24.0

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
    func best(_ vertical: Bool) -> Int? {
        let range = (res / 2)...(res - 4)
        let scores = range.map { p in (p, vertical ? err(0, p) : err(p, 0)) }
        let minimum = scores.map(\.1).min()!
        let mean = scores.map(\.1).reduce(0, +) / Double(scores.count)
        guard minimum < repeatTolerance, minimum < mean * 0.72 else { return nil }
        return scores.first { $0.1 <= minimum * 1.2 + 2 }!.0
    }
    guard let pw = best(false), let ph = best(true) else { return source }
    let ox = (res - pw) / 2, oy = (res - ph) / 2
    var crop = blank(pw, ph)
    for y in 0..<ph { for x in 0..<pw { for ch in 0..<4 { crop[x, y, ch] = source[ox + x, oy + y, ch] } } }
    return crop
}

func atlas(_ tiles: [Pixels]) -> Pixels {
    var a = blank(res * 4, res * 4)
    for (t, tile) in tiles.enumerated() {
        for y in 0..<res { for x in 0..<res { for ch in 0..<4 {
            a[(t % 4) * res + x, (t / 4) * res + y, ch] = tile[x, y, ch]
        } } }
    }
    return a
}

func write(_ p: Pixels, _ name: String) {
    let image = toCGImage(p)
    let url = out.appendingPathComponent(name)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    CGImageDestinationFinalize(dest)
}

try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let (floors, _) = cut(load("floors"), key: false)
let (walls, _) = cut(load("walls"), key: false)
let (rawFurniture, _) = cut(load("furniture"), key: true)
let furniture = rawFurniture.enumerated().map { idx, tile in
    fitInCell(idx == 10 ? rectifyTrapezoid(tile) : tile)
}
let (people, _) = cut(load("people"), key: true)

if mode == "smooth" {
    print("bake: smooth \(res)px RGBA (full colour)")
    write(atlas(walls), "\(prefix)-walls.png")
    write(atlas(furniture), "\(prefix)-furniture.png")
    write(atlas(people), "\(prefix)-people.png")
    for (i, tile) in floors.enumerated() {
        write(repeatCrop(tile, from: tile), String(format: "%@-floor-%02d.png", prefix, i))
    }
} else {
    let palette = buildPalette(floors + walls + furniture + people, size: colours)
    print("bake: \(res)px pixel art, shared \(palette.count)-colour palette")
    write(atlas(walls.map { snap($0, palette) }), "\(prefix)-walls.png")
    write(atlas(furniture.map { outlined(snap($0, palette)) }), "\(prefix)-furniture.png")
    write(atlas(people.map { outlined(snap($0, palette)) }), "\(prefix)-people.png")
    for (i, tile) in floors.enumerated() {
        write(repeatCrop(tile, from: snap(tile, palette)), String(format: "%@-floor-%02d.png", prefix, i))
    }
}
