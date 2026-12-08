import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders ALIBI's 1024x1024 app icon from the baked pixel tiles: a corner
// of a room with a damask wall and a window, a checker floor with its dark
// squares lifted, a body on the floor and one person standing over it. One
// art pixel is 8 icon pixels, so the icon is the board's own art, not a redraw.
//
// swift scripts/generate-alibi-icon.swift ALIBI/Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write("usage: generate-alibi-icon.swift <output.png>\n".data(using: .utf8)!)
    exit(1)
}

let pixelDir = "ALIBI/Resources/Pixel"
func load(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: "\(pixelDir)/\(name).png")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        FileHandle.standardError.write("missing \(url.path)\n".data(using: .utf8)!)
        exit(1)
    }
    return image
}
func tile(_ atlas: CGImage, _ index: Int) -> CGImage {
    let side = atlas.width / 4
    return atlas.cropping(to: CGRect(x: (index % 4) * side, y: (index / 4) * side, width: side, height: side))!
}

let walls = load("alibi-walls"), people = load("alibi-people")
let checker = load("alibi-floor-00")

// Art canvas, 128 by 128, top-left origin by hand.
let art = 128
let space = CGColorSpaceCreateDeviceRGB()
let canvas = CGContext(data: nil, width: art, height: art, bitsPerComponent: 8, bytesPerRow: 0,
                       space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
canvas.interpolationQuality = .none
func draw(_ image: CGImage, x: Int, y: Int, w: Int? = nil, h: Int? = nil) {
    let w = w ?? image.width, h = h ?? image.height
    canvas.draw(image, in: CGRect(x: x, y: art - y - h, width: w, height: h))
}
func fill(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
    canvas.setFillColor(red: r, green: g, blue: b, alpha: 1)
    canvas.fill(CGRect(x: x, y: art - y - h, width: w, height: h))
}

// Floor: the checker repeat crop, tiled from the top-left of the floor.
for y in stride(from: 48, to: art, by: checker.height) {
    for x in stride(from: 0, to: art, by: checker.width) { draw(checker, x: x, y: y) }
}
// Lift the dark squares to a warm mid brown (lighten keeps the cream ones), so the
// floor does not shimmer at small sizes. The studio's "softer" (studio/alibi/icon.html).
canvas.setBlendMode(.lighten)
fill(0x8f / 255, 0x7a / 255, 0x64 / 255, 0, 48, art, art - 48)
canvas.setBlendMode(.normal)
// Wall: cap and skirting from the panelling tile, paper from red damask,
// each the middle half of its sheet cell, repeated every 32 art pixels.
let panelling = tile(walls, 5), damask = tile(walls, 2), window = tile(walls, 12)
let cap = panelling.cropping(to: CGRect(x: 16, y: 2, width: 32, height: 12))!
let paper = damask.cropping(to: CGRect(x: 16, y: 19, width: 32, height: 33))!
let skirting = panelling.cropping(to: CGRect(x: 16, y: 58, width: 32, height: 4))!
for x in stride(from: 0, to: art, by: 32) {
    draw(cap, x: x, y: 0)
    draw(paper, x: x, y: 12)
    draw(skirting, x: x, y: 45)
}
draw(window.cropping(to: CGRect(x: 20, y: 23, width: 24, height: 26))!, x: 14, y: 14)
// The body, and the person standing over it.
draw(tile(people, 14), x: 30, y: 62)
draw(tile(people, 3), x: 62, y: 30)

let icon = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                     space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
icon.interpolationQuality = .none
icon.draw(canvas.makeImage()!, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, icon.makeImage()!, nil)
guard CGImageDestinationFinalize(dest) else { exit(1) }
print("wrote \(out.path)")
