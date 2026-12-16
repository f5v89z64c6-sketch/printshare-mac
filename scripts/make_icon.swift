// Draws the PrintShare icon (1024×1024 PNG). Original artwork, no system images.
// Usage: make_icon <output.png>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { exit(1) }

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}
func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}
func fill(_ rect: CGRect, _ radius: CGFloat, _ c: CGColor) {
    ctx.addPath(rounded(rect, radius)); ctx.setFillColor(c); ctx.fillPath()
}

// Background: blue rounded square on the standard macOS icon grid.
let background = CGRect(x: 100, y: 100, width: 824, height: 824)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, 0.3))
ctx.addPath(rounded(background, 185)); ctx.setFillColor(color(0x2563EB)); ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(rounded(background, 185)); ctx.clip()
let gradient = CGGradient(colorsSpace: space, colors: [color(0x60A5FA), color(0x1D4ED8)] as CFArray,
                          locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
ctx.restoreGState()

// Paper going in, at the back.
fill(CGRect(x: 362, y: 600, width: 300, height: 170), 16, color(0xE2E8F0))
// Printer body.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 16, color: color(0x0F172A, 0.25))
fill(CGRect(x: 232, y: 400, width: 560, height: 260), 48, color(0xFFFFFF))
ctx.restoreGState()
// Output slot and status light.
fill(CGRect(x: 312, y: 452, width: 400, height: 28), 14, color(0x1E3A8A))
ctx.addEllipse(in: CGRect(x: 706, y: 594, width: 32, height: 32)); ctx.setFillColor(color(0x22C55E)); ctx.fillPath()
// Printed page coming out, with text lines.
let page = CGRect(x: 352, y: 250, width: 320, height: 216)
fill(page, 12, color(0xFFFFFF))
ctx.addPath(rounded(page, 12)); ctx.setStrokeColor(color(0xCBD5E1)); ctx.setLineWidth(4); ctx.strokePath()
for y in [400, 360, 320] {
    fill(CGRect(x: 392, y: CGFloat(y), width: y == 320 ? 160 : 240, height: 14), 7, color(0x94A3B8))
}

guard let image = ctx.makeImage(),
      let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL,
                                                        UTType.png.identifier as CFString, 1, nil) else { exit(1) }
CGImageDestinationAddImage(destination, image, nil)
exit(CGImageDestinationFinalize(destination) ? 0 : 1)
