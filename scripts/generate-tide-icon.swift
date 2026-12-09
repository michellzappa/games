import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Renders TIDE's grey-box 1024x1024 app icon: one open pink anemone on
// dark wet rock. A placeholder until the look stage draws the icon in the
// house pixel style (docs/tide.md §4).
//
// swift scripts/generate-tide-icon.swift TIDE/Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write("usage: generate-tide-icon.swift <output.png>\n".data(using: .utf8)!)
    exit(1)
}

let side = 1024
let space = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

// Wet rock.
context.setFillColor(CGColor(red: 0.08, green: 0.12, blue: 0.15, alpha: 1))
context.fill(CGRect(x: 0, y: 0, width: side, height: side))
context.setFillColor(CGColor(red: 0.13, green: 0.19, blue: 0.22, alpha: 1))
context.fillEllipse(in: CGRect(x: 140, y: 120, width: 760, height: 700))

let center = CGPoint(x: 512, y: 500)
let ink = CGColor(red: 0.118, green: 0.094, blue: 0.133, alpha: 1)

// Petals: two rings of tentacles, then the mouth.
func petals(count: Int, radius: CGFloat, length: CGFloat, width: CGFloat, color: CGColor, phase: CGFloat) {
    for i in 0..<count {
        let angle = CGFloat(i) / CGFloat(count) * .pi * 2 + phase
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.rotate(by: angle)
        let rect = CGRect(x: radius, y: -width / 2, width: length, height: width)
        let path = CGPath(roundedRect: rect, cornerWidth: width / 2, cornerHeight: width / 2, transform: nil)
        context.addPath(path)
        context.setFillColor(color)
        context.setStrokeColor(ink)
        context.setLineWidth(10)
        context.drawPath(using: .fillStroke)
        context.restoreGState()
    }
}

petals(count: 14, radius: 120, length: 250, width: 78, color: CGColor(red: 0.86, green: 0.42, blue: 0.62, alpha: 1), phase: 0)
petals(count: 14, radius: 90, length: 200, width: 70, color: CGColor(red: 0.95, green: 0.62, blue: 0.75, alpha: 1), phase: .pi / 14)

context.setFillColor(CGColor(red: 0.98, green: 0.82, blue: 0.86, alpha: 1))
context.setStrokeColor(ink)
context.setLineWidth(12)
context.addEllipse(in: CGRect(x: center.x - 120, y: center.y - 120, width: 240, height: 240))
context.drawPath(using: .fillStroke)
context.setFillColor(CGColor(red: 0.62, green: 0.20, blue: 0.36, alpha: 1))
context.fillEllipse(in: CGRect(x: center.x - 46, y: center.y - 46, width: 92, height: 92))

guard let image = context.makeImage() else { exit(1) }
let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { exit(1) }
print("wrote \(url.path)")
