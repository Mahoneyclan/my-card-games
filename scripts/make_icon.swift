// Draws the app icon: three fanned cards on the green table. Every shape is drawn here, so nothing needs a licence.
// Run from the repo: swift scripts/make_icon.swift CardGames/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import AppKit

let size = 1024
guard CommandLine.arguments.count == 2,
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      // No transparency: the App Store refuses icons that have it.
      let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
    fatalError("Usage: swift scripts/make_icon.swift <output.png>")
}

func colour(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
}
let red = colour(0.78, 0.05, 0.1), black = colour(0.08, 0.08, 0.1)

// Each suit fits a box from -1 to 1, y upwards.
func heart() -> CGPath {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: 0, y: -0.95))
    path.addCurve(to: CGPoint(x: -0.95, y: 0.35), control1: CGPoint(x: -0.25, y: -0.6), control2: CGPoint(x: -0.95, y: -0.2))
    path.addCurve(to: CGPoint(x: 0, y: 0.5), control1: CGPoint(x: -0.95, y: 1.0), control2: CGPoint(x: -0.2, y: 1.08))
    path.addCurve(to: CGPoint(x: 0.95, y: 0.35), control1: CGPoint(x: 0.2, y: 1.08), control2: CGPoint(x: 0.95, y: 1.0))
    path.addCurve(to: CGPoint(x: 0, y: -0.95), control1: CGPoint(x: 0.95, y: -0.2), control2: CGPoint(x: 0.25, y: -0.6))
    path.closeSubpath()
    return path
}

func diamond() -> CGPath {
    let path = CGMutablePath()
    path.addLines(between: [CGPoint(x: 0, y: 1), CGPoint(x: 0.74, y: 0), CGPoint(x: 0, y: -1), CGPoint(x: -0.74, y: 0)])
    path.closeSubpath()
    return path
}

/// An upside-down heart on a stem.
func spade() -> CGPath {
    let path = CGMutablePath()
    path.addPath(heart(), transform: CGAffineTransform(translationX: 0, y: 0.12).scaledBy(x: 0.98, y: -0.92))
    path.move(to: CGPoint(x: 0, y: 0))
    path.addQuadCurve(to: CGPoint(x: -0.42, y: -1), control: CGPoint(x: -0.05, y: -0.85))
    path.addLine(to: CGPoint(x: 0.42, y: -1))
    path.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: 0.05, y: -0.85))
    path.closeSubpath()
    return path
}

func drawCard(angle: Double, suit: CGPath, colour suitColour: CGColor, centre: CGPoint, scale: Double) {
    context.saveGState()
    context.translateBy(x: 512, y: 120) // The cards fan out from below the middle.
    context.rotate(by: -angle * .pi / 180)
    let card = CGPath(roundedRect: CGRect(x: -215, y: 90, width: 430, height: 610), cornerWidth: 52, cornerHeight: 52, transform: nil)
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 36, color: colour(0, 0, 0, 0.45))
    context.setFillColor(colour(1, 1, 1))
    context.addPath(card)
    context.fillPath()
    context.setShadow(offset: .zero, blur: 0, color: nil)
    context.translateBy(x: centre.x, y: centre.y)
    context.scaleBy(x: scale, y: scale)
    context.setFillColor(suitColour)
    context.addPath(suit)
    context.fillPath()
    context.restoreGState()
}

let greens = [colour(0.10, 0.47, 0.31), colour(0.03, 0.25, 0.16)] as CFArray
if let gradient = CGGradient(colorsSpace: space, colors: greens, locations: [0, 1]) {
    context.drawRadialGradient(gradient, startCenter: CGPoint(x: 512, y: 620), startRadius: 0,
                               endCenter: CGPoint(x: 512, y: 512), endRadius: 760, options: .drawsAfterEndLocation)
}
// A little smaller, to keep clear of the rounded corners.
context.translateBy(x: 512, y: 512)
context.scaleBy(x: 0.88, y: 0.88)
context.translateBy(x: -512, y: -512)
drawCard(angle: -27, suit: diamond(), colour: red, centre: CGPoint(x: -112, y: 575), scale: 80)
drawCard(angle: 27, suit: heart(), colour: red, centre: CGPoint(x: 112, y: 575), scale: 78)
drawCard(angle: 0, suit: spade(), colour: black, centre: CGPoint(x: 0, y: 395), scale: 150)

guard let image = context.makeImage(),
      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
    fatalError("The icon couldn't be drawn")
}
do {
    try data.write(to: URL(filePath: CommandLine.arguments[1]))
} catch {
    fatalError("The icon couldn't be saved: \(error)")
}
