// Renders the Christmas app icon. The year-round icon is scripts/make-icon.swift;
// scripts/icon-edition picks which one builds.
//
//   swift scripts/make-icon-christmas.swift build/AppIcon.iconset [build/AppIcon.icon]
//
// The .iconset becomes AppIcon.icns with `iconutil -c icns`, for macOS 13–15. The optional Icon
// Composer file is the same artwork for macOS 26+; compile it with `actool`.
//
// The Christmas edition of the original mark, the same geometry as site/assets/logo-christmas.svg: the
// corner brackets are candy canes, the outline square a gold ribbon and the solid square a
// present, on a pine-green tile with falling snow and a gold star.
import AppKit

let args = CommandLine.arguments
let outDir = URL(fileURLWithPath: args.count > 1 ? args[1] : "AppIcon.iconset")
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let pineTop = rgb(0x2E7D52), pineBottom = rgb(0x11432C)
let gold = rgb(0xFFCF1A), red = rgb(0xE3342B), knot = rgb(0xB8241D)
let giftTop = rgb(0xFFD84A), giftBottom = rgb(0xF2B90C)
let white = rgb(0xFFFFFF)

/// Snowflakes outside the mark: x, y, radius, opacity.
let snow: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (180, 105, 3, 0.35), (395, 81, 8, 0.35), (433, 133, 3, 0.9), (221, 144, 8, 0.9), (66, 284, 4, 0.35), (462, 60, 4, 0.7), (335, 85, 8, 0.5), (67, 66, 4, 0.9), (383, 342, 4, 0.35), (418, 355, 5, 0.35), (91, 221, 5, 0.5), (443, 222, 3, 0.7), (255, 384, 3, 0.35), (448, 245, 3, 0.35), (423, 190, 6, 0.7), (113, 91, 3, 0.5), (372, 96, 4, 0.9), (209, 416, 3, 0.5), (422, 394, 8, 0.7), (345, 466, 6, 0.5), (105, 116, 4, 0.5), (45, 399, 4, 0.7), (162, 103, 8, 0.7), (94, 411, 8, 0.35), (237, 416, 8, 0.9), (122, 465, 6, 0.5), (87, 300, 3, 0.35), (450, 305, 3, 0.5), (305, 104, 5, 0.7), (90, 251, 6, 0.9), (249, 77, 3, 0.7), (129, 451, 5, 0.5), (338, 435, 8, 0.7), (463, 413, 5, 0.7), (432, 194, 4, 0.7), (381, 368, 4, 0.5), (394, 360, 4, 0.5), (53, 52, 5, 0.9)
]

func linear(_ ctx: CGContext, _ top: CGColor, _ bottom: CGColor, from y0: CGFloat, to y1: CGFloat) {
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray,
                              locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1), options: [])
}

/// A soft shadow below what's drawn until `endShadow`, cast by the group as a whole.
func beginShadow(_ ctx: CGContext, scale: CGFloat) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -8 * scale), blur: 16 * scale, color: rgb(0x04180F, 0.45))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
}

func endShadow(_ ctx: CGContext) {
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

/// `fullBleed` draws the tile edge to edge with square corners: macOS 26 masks Icon Composer
/// artwork itself.
func render(_ pixels: Int, fullBleed: Bool = false) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    // 512×512 with y pointing down, like the SVG.
    let s = CGFloat(pixels)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.translateBy(x: 0, y: s)
    var scale = s / 512
    ctx.scaleBy(x: s / 512, y: -s / 512)
    if fullBleed {
        // Map the 480-point tile at (16, 16) onto the whole canvas.
        ctx.scaleBy(x: 512 / 480, y: 512 / 480)
        ctx.translateBy(x: -16, y: -16)
        scale *= 512 / 480
    }

    // Tile: pine green with a warm glow, falling snow and a snowy hill.
    let tileRect = CGRect(x: 16, y: 16, width: 480, height: 480)
    let tile = fullBleed ? CGPath(rect: tileRect, transform: nil)
        : CGPath(roundedRect: tileRect, cornerWidth: 116, cornerHeight: 116, transform: nil)
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    linear(ctx, pineTop, pineBottom, from: 16, to: 496)
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [rgb(0xFFE38A, 0.35), rgb(0xFFE38A, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 280, y: 280), startRadius: 0,
                           endCenter: CGPoint(x: 280, y: 280), endRadius: 240, options: [])
    for (x, y, r, opacity) in snow {
        ctx.setFillColor(rgb(0xFFFFFF, opacity))
        ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    let hill = CGMutablePath()
    hill.move(to: CGPoint(x: 16, y: 452))
    hill.addCurve(to: CGPoint(x: 266, y: 438), control1: CGPoint(x: 96, y: 426), control2: CGPoint(x: 186, y: 422))
    hill.addCurve(to: CGPoint(x: 496, y: 428), control1: CGPoint(x: 356, y: 456), control2: CGPoint(x: 426, y: 448))
    hill.addLine(to: CGPoint(x: 496, y: 496))
    hill.addLine(to: CGPoint(x: 16, y: 496))
    hill.closeSubpath()
    ctx.setFillColor(rgb(0xFFFFFF, 0.95))
    ctx.addPath(hill)
    ctx.fillPath()
    ctx.restoreGState()

    // Gold star in the empty top-right corner.
    let star = CGMutablePath()
    for i in 0..<10 {
        let radius: CGFloat = i % 2 == 0 ? 30 : 12.5
        let angle = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
        let point = CGPoint(x: 404 + radius * cos(angle), y: 112 + radius * sin(angle))
        if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
    }
    star.closeSubpath()
    beginShadow(ctx, scale: scale)
    ctx.setFillColor(gold)
    ctx.addPath(star)
    ctx.fillPath()
    endShadow(ctx)

    beginShadow(ctx, scale: scale)

    // Candy-cane brackets: white with red stripes at 45°.
    let brackets = CGMutablePath()
    brackets.move(to: CGPoint(x: 112, y: 196))
    brackets.addArc(tangent1End: CGPoint(x: 112, y: 112), tangent2End: CGPoint(x: 196, y: 112), radius: 16)
    brackets.addLine(to: CGPoint(x: 196, y: 112))
    brackets.move(to: CGPoint(x: 400, y: 316))
    brackets.addArc(tangent1End: CGPoint(x: 400, y: 400), tangent2End: CGPoint(x: 316, y: 400), radius: 16)
    brackets.addLine(to: CGPoint(x: 316, y: 400))
    let canes = brackets.copy(strokingWithWidth: 34, lineCap: .round, lineJoin: .round, miterLimit: 10)
    ctx.saveGState()
    ctx.addPath(canes)
    ctx.clip()
    ctx.setFillColor(white)
    ctx.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
    ctx.rotate(by: .pi / 4)
    ctx.setFillColor(red)
    for k in -30...30 {
        ctx.fill(CGRect(x: CGFloat(k) * 36, y: -1000, width: 16, height: 2000))
    }
    ctx.restoreGState()

    // Gold ribbon square.
    ctx.setStrokeColor(gold)
    ctx.setLineWidth(26)
    ctx.addPath(CGPath(roundedRect: CGRect(x: 166, y: 166, width: 124, height: 124),
                       cornerWidth: 20, cornerHeight: 20, transform: nil))
    ctx.strokePath()

    // The present: Marquee yellow with a red ribbon and bow.
    let box = CGPath(roundedRect: CGRect(x: 222, y: 222, width: 124, height: 124),
                     cornerWidth: 20, cornerHeight: 20, transform: nil)
    ctx.saveGState()
    ctx.addPath(box)
    ctx.clip()
    linear(ctx, giftTop, giftBottom, from: 222, to: 346)
    ctx.setFillColor(red)
    ctx.fill(CGRect(x: 273, y: 222, width: 22, height: 124))
    ctx.fill(CGRect(x: 222, y: 273, width: 124, height: 22))
    ctx.restoreGState()
    let bow = CGMutablePath()
    bow.move(to: CGPoint(x: 284, y: 224))
    bow.addCurve(to: CGPoint(x: 234, y: 213), control1: CGPoint(x: 262, y: 194), control2: CGPoint(x: 230, y: 196))
    bow.addCurve(to: CGPoint(x: 284, y: 224), control1: CGPoint(x: 237, y: 226), control2: CGPoint(x: 262, y: 226))
    bow.move(to: CGPoint(x: 284, y: 224))
    bow.addCurve(to: CGPoint(x: 334, y: 213), control1: CGPoint(x: 306, y: 194), control2: CGPoint(x: 338, y: 196))
    bow.addCurve(to: CGPoint(x: 284, y: 224), control1: CGPoint(x: 331, y: 226), control2: CGPoint(x: 306, y: 226))
    ctx.setFillColor(red)
    ctx.addPath(bow)
    ctx.fillPath()
    ctx.setFillColor(knot)
    ctx.fillEllipse(in: CGRect(x: 273, y: 211, width: 22, height: 22))

    endShadow(ctx)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
for (name, pixels) in sizes {
    try render(pixels).write(to: outDir.appendingPathComponent("\(name).png"))
}
print("Wrote \(outDir.path)")

// Icon Composer file: the full artwork as one layer, in light and dark mode alike (it is
// already a dark, colorful icon).
// Schema: https://github.com/dfabulich/unofficial-apple-icon-composer-json-schema
if args.count > 2 {
    let icon = URL(fileURLWithPath: args[2])
    let assets = icon.appendingPathComponent("Assets")
    try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
    try render(1024, fullBleed: true).write(to: assets.appendingPathComponent("artwork.png"))
    let json = """
    {
      "fill" : {
        "solid" : "srgb:0.12157,0.36078,0.23529,1.00000"
      },
      "groups" : [
        {
          "layers" : [
            {
              "glass" : false,
              "image-name" : "artwork.png",
              "name" : "Artwork"
            }
          ],
          "shadow" : {
            "kind" : "neutral",
            "opacity" : 0.3
          },
          "specular" : true
        }
      ],
      "supported-platforms" : {
        "squares" : "shared"
      }
    }
    """
    try Data(json.utf8).write(to: icon.appendingPathComponent("icon.json"))
    print("Wrote \(icon.path)")
}
